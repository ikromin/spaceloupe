import SpaceloupeCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            if model.result == nil && !model.isScanning {
                WelcomeView()
            } else {
                HStack(spacing: 0) {
                    SidebarView().frame(width: 220)
                    if model.isScanning { ScanningView() } else { BrowserView() }
                }
            }
        }
        .background(Theme.window)
        .ignoresSafeArea()
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshSystemState()
        }
        .alert("That item is no longer there", isPresented: Binding(
            get: { model.missingItem != nil }, set: { if !$0 { model.missingItem = nil } }
        )) {
            Button("Rescan") { model.rescan() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("“\(model.missingItem ?? "")” was moved or deleted after the last scan.")
        }
    }
}

struct SidebarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            heading("Locations")
            ForEach(model.volumes) { volume in
                let shown = model.volume?.path == volume.path
                row(volume.name, size: volume.used,
                    current: shown && !model.showsLargest && model.folder?.parent == nil) { model.show(volume) }
            }
            ForEach(model.shortcuts) { place in
                row(place.name, size: place.node.size,
                    current: !model.showsLargest && model.folder === place.node) { model.go(to: place.node) }
            }
            if model.result != nil {
                heading("Across the disk").padding(.top, 16)
                row("Largest files", size: nil, current: model.showsLargest) { model.showLargest() }
            }
            Spacer(minLength: 0)
        }
        .disabled(model.isScanning)
        .padding(EdgeInsets(top: 48, leading: 12, bottom: 18, trailing: 12))
        .frame(maxHeight: .infinity)
        .background(Theme.sidebar)
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.muted).padding(.horizontal, 10).padding(.bottom, 4)
    }

    private func row(_ name: String, size: Int64?, current: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(name).fontWeight(current ? .semibold : .regular).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                if let size { Text(size.asSize).font(.system(size: 12)).foregroundStyle(Theme.muted).fixedSize() }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
        }
        .buttonStyle(QuietButton(background: current ? Theme.current : .clear))
        .accessibilityAddTraits(current ? .isSelected : [])
    }
}

struct ShareBar: View {
    let share: Double
    let color: Color
    var track = Theme.track

    var body: some View {
        GeometryReader { space in
            Capsule().fill(track)
            Capsule().fill(color).frame(width: max(3, space.size.width * min(1, max(0, share))))
        }
        .accessibilityHidden(true)
    }
}

struct ScanningView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        let progress = model.progress ?? ScanProgress()
        VStack(spacing: 0) {
            CoverageView().padding(.top, 24)
            Divider()
            VStack(alignment: .leading, spacing: 14) {
                Image(nsImage: Artwork.logo).resizable().frame(width: 130, height: 130).accessibilityHidden(true)
                Text("Scanning \(model.volume?.name ?? "")").font(.system(size: 28, weight: .bold))
                Text("\(progress.bytes.asSize) in \(progress.files.formatted()) files so far").monospacedDigit().foregroundStyle(Theme.muted)
                Button("Cancel") { model.cancelScan() }.keyboardShortcut(.cancelAction)
            }
            .frame(maxWidth: 420, alignment: .leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct WelcomeView: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var chosen = "/"

    var body: some View {
        VStack(spacing: 0) {
            Theme.sidebar.frame(height: 38)
            banner
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("See what is filling your Mac").font(.system(size: 32, weight: .bold))
                    Text("Scan a disk, find the big folders, then open where they live in Finder.").foregroundStyle(Theme.muted)
                }
                ScrollView {
                    VStack(spacing: 8) { ForEach(model.volumes) { disk($0) } }
                }
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(model.hasFullDiskAccess ? "Full Disk Access is on" : "Allow Full Disk Access",
                              systemImage: model.hasFullDiskAccess ? "checkmark.circle.fill" : "lock.fill").fontWeight(.semibold)
                        Text(model.hasFullDiskAccess
                             ? "Every folder you own can be measured."
                             : "macOS hides Mail, Messages and some app folders until you turn this on. Without it, their sizes are missing.")
                            .foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if !model.hasFullDiskAccess {
                        Button("Open System Settings") { model.openFullDiskAccessSettings() }.controlSize(.large)
                    }
                }
                HStack {
                    Text("The app only reads sizes. It never deletes anything.").foregroundStyle(Theme.muted)
                    Spacer()
                    if let volume = model.volumes.first(where: { $0.path == chosen }) ?? model.volumes.first {
                        Button("Scan \(volume.name)") { model.show(volume) }.buttonStyle(MainButton()).keyboardShortcut(.defaultAction)
                    }
                }
            }
            .font(.system(size: 14))
            .padding(EdgeInsets(top: 28, leading: 40, bottom: 28, trailing: 40))
            .frame(maxWidth: 760, maxHeight: .infinity)
        }
    }

    private func disk(_ volume: Volume) -> some View {
        Button { chosen = volume.path } label: {
            VStack(spacing: 8) {
                HStack {
                    Image(systemName: chosen == volume.path ? "largecircle.fill.circle" : "circle").foregroundStyle(Theme.accent)
                    Text(volume.name).fontWeight(.semibold)
                    Spacer()
                    Text("\(volume.used.asSize) used, \(volume.available.asSize) free")
                }
                ShareBar(share: Double(volume.used) / Double(volume.total), color: Theme.bar, track: Theme.window).frame(height: 10)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.sidebar))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen == volume.path ? .isSelected : [])
    }

    /// Starts below the window controls, which sit on a plain strip of their own.
    private var banner: some View {
        HStack(spacing: 20) {
            Image(nsImage: Artwork.logo).resizable().frame(width: 168, height: 168)
            Text("Spaceloupe").font(.system(size: 46, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 190)
        .background { Image(nsImage: Artwork.header).resizable().scaledToFill() }
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Spaceloupe")
    }
}
