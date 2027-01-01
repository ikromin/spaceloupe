import SpaceloupeCore
import SwiftUI

/// The whole disk as one bar: what the scan has accounted for, what it has not, volumes that share the disk, and what is free.
struct CoverageView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let disk = model.coverage {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(disk.accountedPercent)% of the space used by \(model.volume?.name ?? "this disk") is accounted for").fontWeight(.semibold)
                    Spacer()
                    Text("\(disk.used.asSize) used of \(disk.total.asSize)").foregroundStyle(Theme.muted)
                }
                .monospacedDigit()
                bar(disk)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 22) { keys(disk) }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 22, alignment: .leading)], alignment: .leading, spacing: 6) { keys(disk) }
                }
                if !model.isScanning, let blocked = model.result?.unreadable, !blocked.isEmpty { blockedNote(blocked) }
            }
            .font(.system(size: 13))
            .padding(.horizontal, 24).padding(.vertical, 14)
            .accessibilityElement(children: .contain)
        }
    }

    private func bar(_ disk: DiskCoverage) -> some View {
        GeometryReader { space in
            let scale = disk.total > 0 ? space.size.width / Double(disk.total) : 0
            HStack(spacing: 0) {
                Theme.bar.frame(width: Double(disk.accountedFor) * scale)
                Theme.unknown.frame(width: Double(disk.notAccountedFor) * scale)
                Theme.otherVolume.frame(width: Double(disk.otherVolumes) * scale)
                Theme.track
            }
        }
        .frame(height: 16)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .accessibilityHidden(true)
    }

    @ViewBuilder private func keys(_ disk: DiskCoverage) -> some View {
        key("Accounted for", disk.accountedFor, Theme.bar)
        key(model.isScanning ? "Not scanned yet" : "Not accounted for", disk.notAccountedFor, Theme.unknown)
            .help("Folders macOS blocked, snapshots, system data, and space macOS will free when needed.")
        ForEach(model.volume?.neighbours ?? [], id: \.name) { other in
            key(other.name, other.used, Theme.otherVolume).help("\(other.name) shares this disk. Scan it from the sidebar.")
        }
        key("Free", disk.free, Theme.track)
    }

    private func key(_ name: String, _ size: Int64, _ color: Color) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(name).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle)
            Text(size.asSize).fontWeight(.semibold).monospacedDigit().fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private func blockedNote(_ folders: [String]) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.fill").foregroundStyle(Theme.accent)
            Text("macOS blocked \(folders.count.formatted()) \(folders.count == 1 ? "folder" : "folders"), so \(folders.count == 1 ? "its size is" : "their sizes are") not accounted for.")
                .help(folders.prefix(20).joined(separator: "\n"))
            if !model.hasFullDiskAccess {
                Button("Allow Full Disk Access") { model.openFullDiskAccessSettings() }
            }
        }
    }
}
