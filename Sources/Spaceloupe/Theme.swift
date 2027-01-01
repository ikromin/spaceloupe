import SpaceloupeCore
import SwiftUI

/// The plain `State` property wrapper. From the macOS 27 SDK on, `@State` is a macro whose plugin
/// comes only with Xcode, so this name keeps the app building with just the Command Line Tools.
typealias ViewState = SwiftUI.State

/// Pictures the build script puts in the app. `Art/render.mjs` draws them.
enum Artwork {
    static let logo = NSImage(named: "Logo") ?? NSImage()
    static let header = NSImage(named: "Header") ?? NSImage()
}

enum Theme {
    static let window = color(0xFFFFFF, 0x191B20)
    static let sidebar = color(0xECEEF2, 0x23262D)
    static let muted = color(0x59606C, 0xA4ABB7)
    static let line = color(0xDDE0E6, 0x343841)
    static let track = color(0xE3E7EE, 0x30353F)
    static let bar = color(0x1F5FBF, 0x6BA3F5)
    static let unknown = color(0xF2A600, 0xD28E05)
    static let otherVolume = color(0x6A4CE2, 0x9887EF)
    static let fileBar = color(0x7D8694, 0x7D8694)
    static let selectedRow = color(0xFDEADD, 0x472A1A)
    static let accent = color(0xBF4209, 0xC8480D)
    static let hover = Color.gray.opacity(0.14)
    static let current = Color.gray.opacity(0.26)

    static let file = rgb(0x606875)
    private static let folders = [rgb(0x174C9F), rgb(0x1F5FBF), rgb(0x2768C9)]
    static func folder(rank: Int) -> Color { folders[min(rank, folders.count - 1)] }

    private static func rgb(_ hex: Int) -> Color { Color(nsColor: ns(hex)) }

    private static func ns(_ hex: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }

    private static func color(_ light: Int, _ dark: Int) -> Color {
        let lightColor = ns(light), darkColor = ns(dark)
        return Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? darkColor : lightColor
        })
    }
}

extension Int64 {
    var asSize: String { formatted(.byteCount(style: .file)) }
}

/// A flat button that shades under the pointer.
struct QuietButton: ButtonStyle {
    var background = Color.clear
    @ViewState private var hovering = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 8).fill(hovering && enabled ? Theme.hover : .clear))
            .background(RoundedRectangle(cornerRadius: 8).fill(background))
            .opacity(!enabled ? 0.35 : configuration.isPressed ? 0.6 : 1)
            .onHover { hovering = $0 }
    }
}

struct MainButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(height: 38)
            .background(RoundedRectangle(cornerRadius: 9).fill(Theme.accent))
            .brightness(configuration.isPressed ? -0.08 : 0)
            .opacity(enabled ? 1 : 0.35)
    }
}

/// What a click, double-click and right-click do, the same on the map and in the list.
struct ItemActions: ViewModifier {
    @EnvironmentObject private var model: AppModel
    let node: Node

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(TapGesture(count: 2).onEnded { model.enter(node) })
            .simultaneousGesture(TapGesture().onEnded { model.selection = node })
            .contextMenu {
                Button(node.isSmallFiles ? "Open Folder in Finder" : "Open Parent in Finder") { model.openParentInFinder(node) }
                if node.isFolder {
                    Button("Open This Folder in Finder") { model.openInFinder(node) }
                    Button("Look Inside") { model.enter(node) }
                }
                Divider()
                Button("Copy Path") { model.copyPath(node) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(node.name), \(node.size.asSize)")
            .accessibilityAddTraits(model.selection === node ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { model.selection = node }
            .accessibilityAction(named: "Open parent in Finder") { model.openParentInFinder(node) }
            .accessibilityAction(named: "Look inside") { model.enter(node) }
    }
}
