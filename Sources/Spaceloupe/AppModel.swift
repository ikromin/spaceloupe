import AppKit
import SpaceloupeCore

struct Volume: Identifiable, Equatable {
    let path: String
    let name: String
    let total: Int64
    let available: Int64
    /// Other volumes that draw on the same physical space, as APFS volumes in one container do.
    var neighbours: [Neighbour] = []
    var id: String { path }

    struct Neighbour: Equatable {
        let name: String
        let used: Int64
    }

    var usedByNeighbours: Int64 { neighbours.reduce(0) { $0 + $1.used } }
    /// Used by this volume alone. For the startup disk this includes its hidden system volumes.
    var used: Int64 { max(0, total - available - usedByNeighbours) }

    static func mounted() -> [Volume] {
        let keys: Set<URLResourceKey> = [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeIsLocalKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: Array(keys), options: .skipHiddenVolumes) ?? []
        var found: [Volume] = urls.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys), values.volumeIsLocal == true,
                  let total = values.volumeTotalCapacity, total > 0 else { return nil }
            return Volume(path: url.path, name: values.volumeName ?? url.lastPathComponent,
                          total: Int64(total), available: Int64(values.volumeAvailableCapacity ?? 0))
        }

        let disks = found.map { physicalDisk(of: $0.path) }
        let own = found.map { spaceUsed(by: $0.path) }
        for i in found.indices {
            guard let disk = disks[i] else { continue }
            let others = found.indices.filter { $0 != i && disks[$0] == disk }
            // Seen from a second volume, the startup disk is more than its own sealed system volume: it also
            // has the Data volume and hidden ones. So it gets whatever the visible volumes do not explain.
            found[i].neighbours = others.compactMap { other in
                if found[other].path == "/" {
                    let visible = found.indices.filter { $0 != other && disks[$0] == disk }.reduce(Int64(0)) { $0 + (own[$1] ?? 0) }
                    return Neighbour(name: found[other].name, used: max(0, found[other].total - found[other].available - visible))
                }
                return own[other].map { Neighbour(name: found[other].name, used: $0) }
            }
        }
        return found.sorted { ($0.path == "/" ? 0 : 1, $0.name) < ($1.path == "/" ? 0 : 1, $1.name) }
    }

    /// The part of a device name that volumes sharing space have in common, such as "/dev/disk3" of "/dev/disk3s5".
    private static func physicalDisk(of path: String) -> String? {
        var info = statfs()
        guard statfs(path, &info) == 0 else { return nil }
        let device = withUnsafeBytes(of: &info.f_mntfromname) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        guard device.hasPrefix("/dev/disk") else { return nil }
        return "/dev/disk" + device.dropFirst("/dev/disk".count).prefix { $0.isNumber }
    }

    /// Bytes used by one volume. The usual free-space calls cannot tell volumes in a container apart.
    private static func spaceUsed(by path: String) -> Int64? {
        var request = attrlist()
        request.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT)
        request.volattr = attrgroup_t(bitPattern: Int32(truncatingIfNeeded: ATTR_VOL_INFO)) | attrgroup_t(ATTR_VOL_SPACEUSED)
        var reply = [UInt8](repeating: 0, count: 64)
        // The reply is a 4-byte length, then the 8-byte value.
        guard getattrlist(path, &request, &reply, reply.count, 0) == 0 else { return nil }
        return reply.withUnsafeBytes {
            $0.loadUnaligned(as: UInt32.self) >= 12 ? $0.loadUnaligned(fromByteOffset: 4, as: Int64.self) : nil
        }
    }
}

struct Shortcut: Identifiable {
    let name: String
    let node: Node
    var id: String { name }
}

@MainActor
final class AppModel: ObservableObject {
    nonisolated static let listLimit = 300

    @Published private(set) var volumes = Volume.mounted()
    @Published private(set) var volume: Volume?
    @Published private(set) var result: ScanResult?
    @Published private(set) var progress: ScanProgress?
    @Published private(set) var folder: Node?
    @Published private(set) var showsLargest = false
    @Published private(set) var items: [Node] = []
    @Published private(set) var hasFullDiskAccess = AppModel.checkFullDiskAccess()
    @Published private(set) var copiedPath: String?
    @Published var selection: Node?
    @Published var missingItem: String?
    @Published var query = "" {
        didSet { if query != oldValue { refreshItems(after: .milliseconds(200)) } }
    }

    private var scanner: DiskScanner?
    /// Finished scans, by volume path, so switching disks does not scan again.
    private var results: [String: ScanResult] = [:]
    private var itemsTask: Task<Void, Never>?

    var isScanning: Bool { progress != nil }
    var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }
    var canGoUp: Bool { showsLargest || folder?.parent != nil }

    /// The disk being scanned or shown, and how much of it the scan explains so far.
    var coverage: DiskCoverage? {
        guard let volume else { return nil }
        let scanned = progress?.bytes ?? result?.root.size ?? 0
        return DiskCoverage(total: volume.total, free: volume.available, otherVolumes: volume.usedByNeighbours, scanned: scanned)
    }

    /// Folders people look for first, on the disk being shown.
    var shortcuts: [Shortcut] {
        guard let root = result?.root else { return [] }
        let home = NSHomeDirectory()
        return [("Home", home), ("Applications", "/Applications"), ("Downloads", home + "/Downloads"), ("Library", home + "/Library")]
            .compactMap { name, path in root.descendant(atPath: path).map { Shortcut(name: name, node: $0) } }
    }

    // MARK: Scanning

    func show(_ volume: Volume) {
        guard !isScanning else { return }
        if let known = results[volume.path] {
            self.volume = volume
            result = known
            go(to: known.root)
        } else {
            scan(volume)
        }
    }

    func rescan() {
        if let volume { scan(volume, returningTo: folder?.path) }
    }

    func cancelScan() { scanner?.cancel() }

    private func scan(_ target: Volume, returningTo path: String? = nil) {
        guard !isScanning else { return }
        refreshSystemState()
        let scanner = DiskScanner(path: target.path, name: target.name)
        self.scanner = scanner
        let previous = volume
        volume = volumes.first { $0.path == target.path } ?? target
        progress = ScanProgress()

        let ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled else { return }
                self?.progress = scanner.progress
            }
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let found = scanner.run()
            Task { @MainActor [weak self] in
                ticker.cancel()
                self?.finishScan(found, of: target, previous: previous, returningTo: path)
            }
        }
    }

    private func finishScan(_ found: ScanResult?, of target: Volume, previous: Volume?, returningTo path: String?) {
        progress = nil
        scanner = nil
        guard let found else {
            volume = previous
            return
        }
        refreshSystemState()
        volume = volumes.first { $0.path == target.path } ?? target
        results[target.path] = found
        result = found
        let start = path ?? NSHomeDirectory()
        let node = found.root.descendant(atPath: start)
        go(to: node?.isFolder == true ? node! : found.root)
    }

    func refreshSystemState() {
        volumes = Volume.mounted()
        hasFullDiskAccess = Self.checkFullDiskAccess()
    }

    /// macOS has no call for this. Its own privacy database can be opened only with Full Disk Access.
    private static func checkFullDiskAccess() -> Bool {
        let file = open(NSHomeDirectory() + "/Library/Application Support/com.apple.TCC/TCC.db", O_RDONLY)
        guard file >= 0 else { return false }
        close(file)
        return true
    }

    func openFullDiskAccessSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }

    // MARK: Moving around

    func go(to node: Node) {
        guard node.isFolder else { return }
        folder = node
        showsLargest = false
        query = ""
        refreshItems()
    }

    func enter(_ node: Node) {
        if node.isFolder { go(to: node) }
    }

    func goUp() {
        if showsLargest {
            if let root = result?.root { go(to: root) }
        } else if let parent = folder?.parent {
            let child = folder
            go(to: parent)
            selection = child
        }
    }

    func showLargest() {
        showsLargest = true
        query = ""
        refreshItems()
    }

    private func refreshItems(after delay: Duration = .zero) {
        itemsTask?.cancel()
        guard let root = result?.root, let folder else { return }
        let text = query, largest = showsLargest, searching = isSearching
        if !largest && !searching {
            setItems(folder.children)
            return
        }
        itemsTask = Task {
            if delay > .zero { try? await Task.sleep(for: delay) }
            guard !Task.isCancelled else { return }
            let found = await Task.detached(priority: .userInitiated) {
                searching ? (largest ? root : folder).search(text, limit: AppModel.listLimit) : root.largestFiles(limit: 100)
            }.value
            if !Task.isCancelled { setItems(found) }
        }
    }

    private func setItems(_ found: [Node]) {
        items = found
        selection = found.first
    }

    // MARK: Finder

    /// Opens the folder that contains the item, with the item selected.
    func openParentInFinder(_ node: Node) {
        selection = node
        if node.isSmallFiles || node.parent == nil {
            openInFinder(node)
        } else if confirmExists(node) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: node.path)])
        }
    }

    /// Opens the folder itself.
    func openInFinder(_ node: Node) {
        if confirmExists(node) { NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: node.path) }
    }

    func copyPath(_ node: Node) {
        let path = node.path
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
        copiedPath = path
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            if copiedPath == path { copiedPath = nil }
        }
    }

    private func confirmExists(_ node: Node) -> Bool {
        // lstat, so a link whose target is gone still counts as being there.
        var info = stat()
        if lstat(node.path, &info) == 0 { return true }
        missingItem = node.name
        return false
    }
}
