import SpaceloupeCore
import SwiftUI

struct BrowserView: View {
    @EnvironmentObject private var model: AppModel
    @FocusState private var searching: Bool

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            CoverageView()
            Divider()
            header
            if model.items.isEmpty {
                Text(model.isSearching ? "Nothing here matches “\(model.query)”." : "This folder is empty.")
                    .foregroundStyle(Theme.muted).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(alignment: .top, spacing: 20) {
                    TreemapView(nodes: model.items)
                    list.frame(minWidth: 280, idealWidth: 400, maxWidth: 460)
                }
                .padding(EdgeInsets(top: 0, leading: 24, bottom: 18, trailing: 20))
            }
            Divider()
            footer
        }
        .font(.system(size: 14))
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Button { model.goUp() } label: { Image(systemName: "chevron.left").fontWeight(.semibold).frame(width: 34, height: 34) }
                .buttonStyle(QuietButton()).disabled(!model.canGoUp)
                .help("Go up one level").accessibilityLabel("Go up one level")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    if model.showsLargest {
                        crumb("Largest files", last: true) {}
                    } else {
                        let chain = model.folder?.ancestry ?? []
                        ForEach(chain) { node in
                            crumb(node.name, last: node === chain.last) { model.go(to: node) }
                        }
                    }
                }
            }
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
                TextField("Search this location", text: $model.query).textFieldStyle(.plain).focused($searching)
                if !model.query.isEmpty {
                    Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted) }
                        .buttonStyle(.plain).accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 10).frame(width: 210, height: 32)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(searching ? Theme.accent : Theme.line))
            .background { Button("Search") { searching = true }.keyboardShortcut("f").opacity(0).accessibilityHidden(true) }
            Button { model.rescan() } label: { Text("Rescan").fontWeight(.medium).padding(.horizontal, 12).frame(height: 32) }
                .buttonStyle(QuietButton()).overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line).allowsHitTesting(false))
        }
        .padding(.horizontal, 16).frame(height: 56)
    }

    private func crumb(_ name: String, last: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: 0) {
            Button(action: action) {
                Text(name).fontWeight(last ? .semibold : .regular).foregroundStyle(last ? Color.primary : Theme.muted)
                    .padding(.horizontal, 7).frame(height: 28)
            }
            .buttonStyle(QuietButton())
            if !last { Text("›").foregroundStyle(Theme.muted) }
        }
        .fixedSize()
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 28, weight: .bold)).lineLimit(1).truncationMode(.middle)
                Text(subtitle).foregroundStyle(Theme.muted)
            }
            Spacer()
            key("Folder", Theme.folder(rank: 1))
            key("File or app", Theme.file)
        }
        .padding(EdgeInsets(top: 18, leading: 24, bottom: 14, trailing: 24))
    }

    private func key(_ name: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(name).font(.system(size: 13)).foregroundStyle(Theme.muted)
        }
        .fixedSize()
    }

    private var title: String {
        if model.isSearching { return "Results for “\(model.query)”" }
        if model.showsLargest { return "Largest files" }
        guard let folder = model.folder else { return "" }
        return folder.path == NSHomeDirectory() ? "Home" : folder.name
    }

    private var subtitle: String {
        let disk = model.volume?.name ?? ""
        if model.isSearching { return "Searching \(model.showsLargest ? disk : model.folder?.name ?? disk)" }
        if model.showsLargest { return "The \(model.items.count) biggest files and apps on \(disk)" }
        guard let folder = model.folder, let date = model.result?.date else { return "" }
        return "\(folder.size.asSize) on disk, scanned at \(date.formatted(date: .omitted, time: .shortened))"
    }

    private var list: some View {
        let shown = model.items.prefix(AppModel.listLimit)
        let largest = max(1, shown.first?.size ?? 1)
        return ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(shown) { node in
                        ItemRow(node: node, share: Double(node.size) / Double(largest), showsParent: model.showsLargest || model.isSearching)
                    }
                    if model.items.count > shown.count {
                        Text("\((model.items.count - shown.count).formatted()) smaller items are not listed.")
                            .font(.system(size: 13)).foregroundStyle(Theme.muted).padding(10)
                    }
                }
            }
            .onChange(of: model.selection?.id) { id in
                if let id { scroller.scrollTo(id) }
            }
        }
    }

    @ViewBuilder private var footer: some View {
        HStack(spacing: 14) {
            if let node = model.selection {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(node.name).fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
                        Text(share(of: node)).foregroundStyle(Theme.muted).fixedSize()
                    }
                    Text(node.path).font(.system(size: 13)).foregroundStyle(Theme.muted)
                        .lineLimit(1).truncationMode(.middle).textSelection(.enabled).help(node.path)
                }
                Spacer(minLength: 0)
                Button { model.copyPath(node) } label: {
                    Text(model.copiedPath == node.path ? "Path copied" : "Copy path").fontWeight(.medium).padding(.horizontal, 12).frame(height: 38)
                }
                .buttonStyle(QuietButton()).fixedSize()
                Button(node.isSmallFiles ? "Open folder in Finder" : "Open parent in Finder") { model.openParentInFinder(node) }
                    .buttonStyle(MainButton()).fixedSize()
            } else {
                Text("Select a folder or file to open it in Finder.").foregroundStyle(Theme.muted)
                Spacer()
            }
        }
        .padding(.horizontal, 24).frame(height: 64)
        .background(Theme.sidebar)
    }

    private func share(of node: Node) -> String {
        guard let parent = node.parent, parent.size > 0 else { return node.size.asSize }
        let share = Double(node.size) / Double(parent.size)
        return "\(node.size.asSize), \(share.formatted(.percent.precision(.fractionLength(0)))) of \(parent.name)"
    }
}

struct ItemRow: View {
    @EnvironmentObject private var model: AppModel
    let node: Node
    let share: Double
    let showsParent: Bool

    var body: some View {
        let selected = model.selection === node
        let finderLabel = node.isSmallFiles ? "Open this folder in Finder" : "Open \(node.parent?.name ?? "parent") in Finder, with \(node.name) selected"
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(node.name).fontWeight(.semibold).lineLimit(1).truncationMode(.middle).layoutPriority(1)
                    if showsParent, let parent = node.parent {
                        Text("in \(parent.name)").font(.system(size: 12)).foregroundStyle(Theme.muted).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    Text(node.size.asSize).monospacedDigit().fixedSize()
                }
                ShareBar(share: share, color: selected ? Theme.accent : node.isFolder ? Theme.bar : Theme.fileBar).frame(height: 6)
            }
            .padding(.leading, 12).padding(.trailing, 4).frame(height: 50)
            .modifier(ItemActions(node: node))

            Button { model.openParentInFinder(node) } label: {
                Image(systemName: "arrow.up.forward.app").font(.system(size: 16)).foregroundStyle(Theme.bar).frame(width: 38, height: 38)
            }
            .buttonStyle(QuietButton()).help(finderLabel).accessibilityLabel(finderLabel)

            Button { model.enter(node) } label: { Image(systemName: "chevron.right").fontWeight(.semibold).frame(width: 32, height: 38) }
                .buttonStyle(QuietButton()).help("Look inside").accessibilityLabel("Look inside \(node.name)")
                .opacity(node.isFolder ? 1 : 0).disabled(!node.isFolder).accessibilityHidden(!node.isFolder)
        }
        .background(RoundedRectangle(cornerRadius: 9).fill(selected ? Theme.selectedRow : .clear))
    }
}

struct TreemapView: View {
    private static let tileLimit = 40
    let nodes: [Node]

    var body: some View {
        GeometryReader { space in
            let shown = Array(nodes.prefix(Self.tileLimit))
            let rest = nodes.dropFirst(Self.tileLimit).reduce(Int64(0)) { $0 + $1.size }
            let rects = Treemap.layout(shown.map { Double($0.size) } + [Double(rest)], in: CGRect(origin: .zero, size: space.size))
            ZStack(alignment: .topLeading) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, node in
                    if rects[index].width > 4 && rects[index].height > 4 {
                        TileView(node: node, rank: index, size: CGSize(width: rects[index].width - 3, height: rects[index].height - 3))
                            .offset(x: rects[index].minX, y: rects[index].minY)
                    }
                }
                if let last = rects.last, last.width > 4, last.height > 4 {
                    RoundedRectangle(cornerRadius: 7).fill(Theme.track)
                        .frame(width: last.width - 3, height: last.height - 3)
                        .offset(x: last.minX, y: last.minY)
                        .help("\((nodes.count - shown.count).formatted()) more items, \(rest.asSize)")
                }
            }
        }
        .accessibilityLabel("Map of space used")
    }
}

struct TileView: View {
    @EnvironmentObject private var model: AppModel
    let node: Node
    let rank: Int
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 7)
                .fill(model.selection === node ? Theme.accent : node.isFolder ? Theme.folder(rank: rank) : Theme.file)
            if node.isFolder && size.width > 110 && size.height > 100 { contents }
            if size.width > 46 && size.height > 28 {
                VStack(alignment: .leading, spacing: 1) {
                    Text(node.name).fontWeight(.semibold)
                    if size.width > 58 && size.height > 48 { Text(node.size.asSize).font(.system(size: 13)) }
                }
                .lineLimit(1)
                .padding(EdgeInsets(top: 6, leading: 9, bottom: 0, trailing: 6))
            }
        }
        .foregroundStyle(.white)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .modifier(ItemActions(node: node))
        .help("\(node.name), \(node.size.asSize)")
    }

    /// A glimpse of what is inside, so a deep folder can be judged before opening it.
    private var contents: some View {
        let children = Array(node.children.prefix(12))
        let share = node.size > 0 ? Double(children.reduce(Int64(0)) { $0 + $1.size }) / Double(node.size) : 0
        let area = CGRect(x: 6, y: 48, width: size.width - 10, height: (size.height - 52) * share)
        let rects = Treemap.layout(children.map { Double($0.size) }, in: area)
        return ForEach(Array(children.enumerated()), id: \.element.id) { index, child in
            let rect = rects[index]
            if rect.width > 5 && rect.height > 5 {
                RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.17))
                    .overlay(alignment: .topLeading) {
                        if rect.width > 60 && rect.height > 26 {
                            Text(child.name).font(.system(size: 12)).lineLimit(1).padding(EdgeInsets(top: 4, leading: 7, bottom: 0, trailing: 4))
                        }
                    }
                    .frame(width: rect.width - 2, height: rect.height - 2)
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
    }
}
