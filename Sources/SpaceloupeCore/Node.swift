import Foundation

/// One entry in a scanned tree. Built by `DiskScanner`; immutable once the scan has returned.
public final class Node: Identifiable, @unchecked Sendable {
    public enum Kind: Sendable {
        case folder
        case file
        /// A folder that Finder shows as a single item, such as an app or a photo library.
        case package
        /// All the files in a folder that are too small to list one by one.
        case smallFiles(count: Int)
    }

    public let name: String
    public let kind: Kind
    public internal(set) var size: Int64
    /// Largest first.
    public internal(set) var children: [Node] = []
    public private(set) weak var parent: Node?
    private let rootPath: String?

    public var id: ObjectIdentifier { ObjectIdentifier(self) }

    init(name: String, kind: Kind, size: Int64 = 0, parent: Node?, rootPath: String? = nil) {
        self.name = name
        self.kind = kind
        self.size = size
        self.parent = parent
        self.rootPath = rootPath
    }

    public var isFolder: Bool {
        if case .folder = kind { return true }
        return false
    }

    public var isSmallFiles: Bool {
        if case .smallFiles = kind { return true }
        return false
    }

    /// The path on disk. A group of small files has the path of the folder that holds them.
    public var path: String {
        if let rootPath { return rootPath }
        guard let parent else { return name }
        if isSmallFiles { return parent.path }
        let base = parent.path
        return base.hasSuffix("/") ? base + name : base + "/" + name
    }

    /// From the root of the scan down to this node.
    public var ancestry: [Node] {
        var chain = [self]
        while let up = chain[chain.count - 1].parent { chain.append(up) }
        return chain.reversed()
    }

    public func isInside(_ folder: Node) -> Bool {
        var up = parent
        while let node = up {
            if node === folder { return true }
            up = node.parent
        }
        return false
    }

    /// Finds the node at an absolute path, if it is in this tree.
    public func descendant(atPath target: String) -> Node? {
        let base = path
        if target == base { return self }
        let prefix = base.hasSuffix("/") ? base : base + "/"
        guard target.hasPrefix(prefix) else { return nil }
        var node = self
        for part in target.dropFirst(prefix.count).split(separator: "/") {
            guard let next = node.children.first(where: { $0.name == part && !$0.isSmallFiles }) else { return nil }
            node = next
        }
        return node
    }

    /// Visits every node below this one. Return false to skip a node's children.
    public func walk(_ visit: (Node) -> Bool) {
        var stack = children
        while let node = stack.popLast() {
            if visit(node) { stack.append(contentsOf: node.children) }
        }
    }

    /// The biggest files and packages anywhere below this node.
    public func largestFiles(limit: Int) -> [Node] {
        var found: [Node] = []
        walk { node in
            switch node.kind {
            case .file, .package: found.append(node)
            case .folder, .smallFiles: break
            }
            return true
        }
        return Array(found.sorted { $0.size > $1.size }.prefix(limit))
    }

    /// Entries below this node whose name contains the text. A match inside a matching folder
    /// is left out, so the sizes never count the same bytes twice.
    public func search(_ text: String, limit: Int) -> [Node] {
        let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wanted.isEmpty else { return [] }
        var found: [Node] = []
        walk { node in
            if node.isSmallFiles { return false }
            if node.name.range(of: wanted, options: [.caseInsensitive, .diacriticInsensitive]) != nil {
                found.append(node)
                return false
            }
            return true
        }
        return Array(found.sorted { $0.size > $1.size }.prefix(limit))
    }

    /// Adds up folder sizes from the bottom and sorts children, largest first.
    func finish() {
        guard !children.isEmpty else { return }
        var total: Int64 = 0
        for child in children {
            child.finish()
            total += child.size
        }
        size = total
        children.sort { $0.size == $1.size ? $0.name < $1.name : $0.size > $1.size }
    }
}
