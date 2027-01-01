
// Added to Node.swift by make-screenshots.sh, in a temporary copy of the source.
public extension Node {
    struct Sample {
        let name: String, kind: Kind, size: Int64, children: [Sample]
        public static func folder(_ name: String, _ children: [Sample]) -> Sample { .init(name: name, kind: .folder, size: 0, children: children) }
        public static func file(_ name: String, _ gigabytes: Double) -> Sample {
            .init(name: name, kind: DiskScanner.isPackage(name) ? .package : .file, size: Int64(gigabytes * 1e9), children: [])
        }
        public static func small(_ count: Int, _ gigabytes: Double) -> Sample {
            .init(name: "\(count.formatted()) smaller files", kind: .smallFiles(count: count), size: Int64(gigabytes * 1e9), children: [])
        }
    }

    static func sampleScan(_ name: String, _ children: [Sample], files: Int) -> ScanResult {
        func build(_ sample: Sample, _ parent: Node) -> Node {
            let node = Node(name: sample.name, kind: sample.kind, size: sample.size, parent: parent)
            node.children = sample.children.map { build($0, node) }
            return node
        }
        let root = Node(name: name, kind: .folder, parent: nil, rootPath: "/")
        root.children = children.map { build($0, root) }
        root.finish()
        return ScanResult(root: root, files: files, unreadable: [], date: Date(timeIntervalSince1970: 1_767_225_600))
    }
}
