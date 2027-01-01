import Foundation
import Testing
@testable import SpaceloupeCore

/// A throwaway folder, removed when the test ends.
final class TempFolder {
    let url: URL
    init() throws {
        url = FileManager.default.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent("SpaceloupeTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    deinit { try? FileManager.default.removeItem(at: url) }

    @discardableResult
    func file(_ path: String, bytes: Int) throws -> URL {
        let target = url.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data((0..<bytes).map { _ in UInt8.random(in: 0...255) }).write(to: target)
        return target
    }

    func scan(limit: Int64 = 50_000) throws -> ScanResult {
        try #require(DiskScanner(path: url.path, name: "Test", smallFileLimit: limit).run())
    }
}

@Suite struct ScannerTests {
    @Test func addsUpFoldersAndSortsBySize() throws {
        let temp = try TempFolder()
        try temp.file("small/a.bin", bytes: 100_000)
        try temp.file("big/b.bin", bytes: 300_000)
        try temp.file("big/deep/c.bin", bytes: 200_000)
        let result = try temp.scan()
        #expect(result.root.children.map(\.name) == ["big", "small"])
        #expect(result.root.size == result.root.children.reduce(0) { $0 + $1.size })
        #expect(result.root.size >= 600_000 && result.root.size < 650_000)
        #expect(result.files == 3)
        #expect(result.unreadable.isEmpty)
    }

    @Test func nodePathsPointAtRealFiles() throws {
        let temp = try TempFolder()
        let file = try temp.file("one/two/three.bin", bytes: 100_000)
        let root = try temp.scan().root
        let node = try #require(root.descendant(atPath: file.path))
        #expect(node.path == file.path)
        #expect(node.parent?.path == file.deletingLastPathComponent().path)
        #expect(node.ancestry.map(\.name) == ["Test", "one", "two", "three.bin"])
        #expect(root.descendant(atPath: "/nowhere") == nil)
    }

    @Test func pathsUnderTheStartupDiskHaveOneSlash() {
        let root = Node(name: "Macintosh HD", kind: .folder, parent: nil, rootPath: "/")
        let users = Node(name: "Users", kind: .folder, parent: root)
        root.children = [users]
        #expect(users.path == "/Users")
        #expect(root.descendant(atPath: "/Users") === users)
    }

    @Test func groupsSmallFiles() throws {
        let temp = try TempFolder()
        for i in 0..<5 { try temp.file("folder/\(i).txt", bytes: 4_000) }
        let folder = try #require(try temp.scan().root.children.first)
        #expect(folder.children.map(\.name) == ["5 smaller files"])
        #expect(folder.children[0].path == folder.path)
        #expect(folder.size >= 20_000)
    }

    @Test func countsHardLinksOnce() throws {
        let temp = try TempFolder()
        let file = try temp.file("a/original.bin", bytes: 400_000)
        try FileManager.default.createDirectory(at: temp.url.appendingPathComponent("b"), withIntermediateDirectories: true)
        try FileManager.default.linkItem(at: file, to: temp.url.appendingPathComponent("b/link.bin"))
        let size = try temp.scan().root.size
        #expect(size >= 400_000 && size < 450_000)
    }

    @Test func doesNotFollowSymbolicLinks() throws {
        let temp = try TempFolder(), other = try TempFolder()
        try other.file("huge.bin", bytes: 500_000)
        try temp.file("a.bin", bytes: 100_000)
        try FileManager.default.createSymbolicLink(at: temp.url.appendingPathComponent("link"), withDestinationURL: other.url)
        try FileManager.default.createSymbolicLink(at: temp.url.appendingPathComponent("loop"), withDestinationURL: temp.url)
        #expect(try temp.scan().root.size < 150_000)
    }

    @Test func packagesAreOneItem() throws {
        let temp = try TempFolder()
        try temp.file("Editor.app/Contents/MacOS/editor", bytes: 200_000)
        try temp.file("Editor.app/Contents/Frameworks/X.framework/x", bytes: 100_000)
        let app = try #require(try temp.scan().root.children.first)
        #expect(app.name == "Editor.app" && !app.isFolder && app.children.isEmpty)
        #expect(app.size >= 300_000)
    }

    @Test func largestFilesAndSearch() throws {
        let temp = try TempFolder()
        try temp.file("Xcode/Xcode data.bin", bytes: 300_000)
        try temp.file("other/xcode.bin", bytes: 100_000)
        try temp.file("other/movie.bin", bytes: 500_000)
        let root = try temp.scan().root
        #expect(root.largestFiles(limit: 2).map(\.name) == ["movie.bin", "Xcode data.bin"])
        #expect(root.search(" XCODE ", limit: 10).map(\.name) == ["Xcode", "xcode.bin"])
        #expect(root.search("  ", limit: 10).isEmpty)
    }

    @Test(.disabled(if: getuid() == 0, "root can read everything"))
    func reportsFoldersItCannotRead() throws {
        let temp = try TempFolder()
        try temp.file("locked/a.bin", bytes: 100_000)
        let locked = temp.url.appendingPathComponent("locked")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path) }
        #expect(try temp.scan().unreadable == [locked.path])
    }

    @Test func cancelledScanReturnsNothing() throws {
        let scanner = DiskScanner(path: try TempFolder().url.path, name: "Test")
        scanner.cancel()
        #expect(scanner.run() == nil)
    }
}

@Suite struct TreemapTests {
    @Test func areasMatchWeightsAndNothingOverlaps() {
        let weights = [287, 137, 105, 34, 17.5, 9.7, 0.2]
        let bounds = CGRect(x: 10, y: 20, width: 600, height: 400)
        let rects = Treemap.layout(weights, in: bounds)
        let total = weights.reduce(0, +)
        #expect(rects.count == weights.count)
        for (rect, weight) in zip(rects, weights) {
            #expect(abs(rect.width * rect.height - weight / total * 240_000) < 0.01)
            #expect(rect.minX >= 9.999 && rect.minY >= 19.999 && rect.maxX <= 610.001 && rect.maxY <= 420.001)
        }
        for i in rects.indices {
            for j in rects.indices where j > i {
                let overlap = rects[i].intersection(rects[j])
                #expect(overlap.isNull || overlap.width * overlap.height < 0.01)
            }
        }
    }

    @Test func handlesEmptyInput() {
        #expect(Treemap.layout([], in: CGRect(x: 0, y: 0, width: 10, height: 10)).isEmpty)
        #expect(Treemap.layout([0, 0], in: CGRect(x: 0, y: 0, width: 10, height: 10)) == [.zero, .zero])
        #expect(Treemap.layout([1], in: .zero) == [.zero])
    }
}

@Suite struct DiskCoverageTests {
    @Test func partsAddUpToTheWholeDisk() {
        let disk = DiskCoverage(total: 1000, free: 300, scanned: 630)
        #expect(disk.used == 700 && disk.accountedFor == 630 && disk.notAccountedFor == 70)
        #expect(disk.accountedFor + disk.notAccountedFor + disk.free == disk.total)
        #expect(disk.accountedPercent == 90)
    }

    @Test func neverClaimsMoreThanIsUsed() {
        let disk = DiskCoverage(total: 1000, free: 300, scanned: 900)
        #expect(disk.accountedFor == 700 && disk.notAccountedFor == 0 && disk.accountedPercent == 100)
    }

    @Test func keepsOtherVolumesApart() {
        let disk = DiskCoverage(total: 1000, free: 100, otherVolumes: 400, scanned: 450)
        #expect(disk.usedHere == 500 && disk.accountedFor == 450 && disk.notAccountedFor == 50)
        #expect(disk.accountedFor + disk.notAccountedFor + disk.otherVolumes + disk.free == disk.total)
        #expect(disk.accountedPercent == 90)
        #expect(DiskCoverage(total: 1000, free: 100, otherVolumes: 5000, scanned: 1).usedHere == 0)
    }

    @Test func roundsDownAndHandlesOddDisks() {
        #expect(DiskCoverage(total: 1000, free: 0, scanned: 999).accountedPercent == 99)
        #expect(DiskCoverage(total: 0, free: 0, scanned: 0).accountedPercent == 100)
        #expect(DiskCoverage(total: 100, free: 500, scanned: 0).used == 0)
    }
}
