// Draws the real interface with made-up data into PNG files. Run through make-screenshots.sh.
import AppKit
import SwiftUI

/// Draws at double resolution, whatever screen this runs on.
final class SampleWindow: NSWindow {
    override var backingScaleFactor: CGFloat { 2 }
}

@MainActor func capture(_ state: AppModel.SampleState, dark: Bool, to file: String) {
    let window = SampleWindow(contentRect: NSRect(x: -4000, y: -4000, width: 1240, height: 780),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.titlebarAppearsTransparent = true
    window.titleVisibility = .hidden
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    let content = NSHostingView(rootView: ContentView().environmentObject(AppModel(sample: state)))
    content.sizingOptions = []  // the window sets the size, not the content
    window.contentView = content
    window.setContentSize(NSSize(width: 1240, height: 780))
    window.orderFrontRegardless()
    RunLoop.main.run(until: Date().addingTimeInterval(1.5))

    // The frame view holds the window controls as well as the content.
    let view = window.contentView!.superview!
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width) * 2, pixelsHigh: Int(view.bounds.height) * 2,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                 bytesPerRow: 0, bitsPerPixel: 0)!
    image.size = view.bounds.size
    view.cacheDisplay(in: view.bounds, to: image)
    try! image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: file))
    window.close()
}

MainActor.assumeIsolated {
    NSApplication.shared.setActivationPolicy(.accessory)
    let folder = CommandLine.arguments[1]
    capture(.welcome, dark: false, to: folder + "/welcome.png")
    capture(.welcome, dark: true, to: folder + "/welcome-dark.png")
    capture(.scanning, dark: false, to: folder + "/scanning.png")
    capture(.home, dark: false, to: folder + "/home.png")
    capture(.home, dark: true, to: folder + "/home-dark.png")
    capture(.largest, dark: false, to: folder + "/largest.png")
}
