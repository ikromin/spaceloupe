import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

public struct ScanProgress: Sendable {
    public var files = 0
    public var bytes: Int64 = 0
    public init() {}
}

public struct ScanResult: Sendable {
    public let root: Node
    public let files: Int
    /// Folders macOS would not let the app read. Their sizes are missing from the tree.
    public let unreadable: [String]
    public let date: Date
}

/// Measures the space that files take on one disk. It only reads directory listings and sizes;
/// it never opens, changes or downloads a file.
public final class DiskScanner: @unchecked Sendable {
    /// Files below this many bytes are grouped, which keeps millions of files out of memory.
    public static let defaultSmallFileLimit: Int64 = 1_000_000

    static let packageExtensions: Set<String> = [
        "app", "photoslibrary", "fcpbundle", "imovielibrary", "tvlibrary", "musiclibrary", "logicx", "band",
        "bundle", "framework", "xcarchive", "sparsebundle", "pvm", "utm", "vmwarevm", "aplibrary", "lrdata",
        "simruntime", "rtfd", "plugin", "kext", "appex", "xpc", "component", "vst", "vst3", "dsym",
    ]

    private struct Job {
        let node: Node
        let path: String
        let insidePackage: Bool
    }

    private struct FileID: Hashable {
        let device: UInt64
        let inode: UInt64
    }

    private let rootPath: String
    private let rootName: String
    private let smallFileLimit: Int64

    // Everything below is guarded by `lock`.
    private let lock = NSCondition()
    private var jobs: [Job] = []
    private var unfinished = 0
    private var cancelled = false
    private var counted = ScanProgress()
    private var seenHardLinks = Set<FileID>()
    private var unreadable: [String] = []

    private var allowedDevices = Set<UInt64>()

    public init(path: String, name: String, smallFileLimit: Int64 = DiskScanner.defaultSmallFileLimit) {
        rootPath = path
        rootName = name
        self.smallFileLimit = smallFileLimit
    }

    public var progress: ScanProgress {
        lock.lock()
        defer { lock.unlock() }
        return counted
    }

    public func cancel() {
        lock.lock()
        cancelled = true
        lock.broadcast()
        lock.unlock()
    }

    /// Runs the scan and blocks until it is done. Call it off the main thread, once per scanner.
    /// Returns nil if it was cancelled.
    public func run() -> ScanResult? {
        #if canImport(Darwin)
        // Listing a cloud folder must not make macOS download it.
        setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS, IOPOL_MATERIALIZE_DATALESS_FILES_OFF)
        #endif
        // The startup disk is several volumes that share their space: system, Data, VM, Preboot and others.
        let helpers = rootPath == "/" ? (try? FileManager.default.contentsOfDirectory(atPath: "/System/Volumes")) ?? [] : []
        for path in [rootPath] + helpers.map({ "/System/Volumes/" + $0 }) {
            var info = stat()
            if lstat(path, &info) == 0 { allowedDevices.insert(UInt64(truncatingIfNeeded: info.st_dev)) }
        }

        let root = Node(name: rootName, kind: .folder, parent: nil, rootPath: rootPath)
        jobs = [Job(node: root, path: rootPath, insidePackage: false)]
        unfinished = 1

        let done = DispatchGroup()
        for _ in 0..<max(4, ProcessInfo.processInfo.activeProcessorCount) {
            done.enter()
            let thread = Thread { [self] in
                while let job = nextJob() { process(job) }
                done.leave()
            }
            thread.qualityOfService = .userInitiated
            thread.start()
        }
        done.wait()

        lock.lock()
        defer { lock.unlock() }
        if cancelled { return nil }
        root.finish()
        return ScanResult(root: root, files: counted.files, unreadable: unreadable.sorted(), date: Date())
    }

    private func nextJob() -> Job? {
        lock.lock()
        defer { lock.unlock() }
        while true {
            if cancelled || unfinished == 0 { return nil }
            if let job = jobs.popLast() { return job }
            lock.wait()
        }
    }

    private func process(_ job: Job) {
        var found: [Job] = []
        var children: [Node] = []
        var links: [(id: FileID, name: String, size: Int64)] = []
        var smallCount = 0
        var smallBytes: Int64 = 0
        var packageBytes: Int64 = 0
        var files = 0
        var bytes: Int64 = 0
        var failed = false

        func add(name: String, size: Int64) {
            bytes += size
            if job.insidePackage {
                packageBytes += size
            } else if size >= smallFileLimit {
                children.append(Node(name: name, kind: .file, size: size, parent: job.node))
            } else {
                smallCount += 1
                smallBytes += size
            }
        }

        if let dir = opendir(job.path) {
            defer { closedir(dir) }
            let descriptor = dirfd(dir)
            let nameOffset = MemoryLayout<dirent>.offset(of: \dirent.d_name)!
            while let entry = readdir(dir) {
                let cName = UnsafeRawPointer(entry).advanced(by: nameOffset).assumingMemoryBound(to: CChar.self)
                if cName[0] == 46 && (cName[1] == 0 || (cName[1] == 46 && cName[2] == 0)) { continue }  // . and ..
                var info = stat()
                guard fstatat(descriptor, cName, &info, AT_SYMLINK_NOFOLLOW) == 0 else { continue }
                let name = String(cString: cName)
                let size = Int64(info.st_blocks) * 512
                let device = UInt64(truncatingIfNeeded: info.st_dev)

                if info.st_mode & S_IFMT == S_IFDIR {
                    let path = job.path.hasSuffix("/") ? job.path + name : job.path + "/" + name
                    guard shouldEnter(path: path, device: device, info: info) else { continue }
                    if job.insidePackage {
                        found.append(Job(node: job.node, path: path, insidePackage: true))
                    } else {
                        let isPackage = Self.isPackage(name)
                        let node = Node(name: name, kind: isPackage ? .package : .folder, parent: job.node)
                        children.append(node)
                        found.append(Job(node: node, path: path, insidePackage: isPackage))
                    }
                } else {
                    files += 1
                    if info.st_nlink > 1 {
                        links.append((FileID(device: device, inode: UInt64(info.st_ino)), name, size))
                    } else {
                        add(name: name, size: size)
                    }
                }
            }
        } else {
            failed = errno == EPERM || errno == EACCES
        }

        lock.lock()
        // A file with several hard links takes its space once.
        for link in links where seenHardLinks.insert(link.id).inserted { add(name: link.name, size: link.size) }
        if job.insidePackage {
            job.node.size += packageBytes
        } else {
            if smallCount > 0 {
                children.append(Node(name: smallCount == 1 ? "1 smaller file" : "\(smallCount.formatted()) smaller files",
                                     kind: .smallFiles(count: smallCount), size: smallBytes, parent: job.node))
            }
            job.node.children = children
        }
        if failed { unreadable.append(job.path) }
        counted.files += files
        counted.bytes += bytes
        jobs.append(contentsOf: found)
        unfinished += found.count - 1
        if unfinished == 0 || !found.isEmpty { lock.broadcast() }
        lock.unlock()
    }

    private func shouldEnter(path: String, device: UInt64, info: stat) -> Bool {
        #if canImport(Darwin)
        if info.st_flags & UInt32(SF_DATALESS) != 0 { return false }  // cloud folder that is not on this Mac
        #endif
        // /Users and friends are doorways into the Data volume, so walking it here too would count files twice.
        if rootPath == "/" && path == "/System/Volumes/Data" { return false }
        return allowedDevices.contains(device)
    }

    static func isPackage(_ name: String) -> Bool {
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return false }
        return packageExtensions.contains(name[name.index(after: dot)...].lowercased())
    }
}
