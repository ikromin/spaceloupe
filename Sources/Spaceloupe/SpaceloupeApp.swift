import SwiftUI

@main
struct SpaceloupeApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        Window("Spaceloupe", id: "main") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 860, minHeight: 600)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1240, height: 780)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Item") {
                Button("Open Parent in Finder") { model.selection.map(model.openParentInFinder) }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                    .disabled(model.selection == nil)
                Button("Look Inside") { model.selection.map(model.enter) }
                    .keyboardShortcut(.downArrow, modifiers: .command)
                    .disabled(model.selection?.isFolder != true)
                Button("Go Up One Level") { model.goUp() }
                    .keyboardShortcut(.upArrow, modifiers: .command)
                    .disabled(!model.canGoUp)
                Divider()
                Button("Copy Path") { model.selection.map(model.copyPath) }
                    .keyboardShortcut("c", modifiers: [.command, .option])
                    .disabled(model.selection == nil)
                Divider()
                Button("Rescan") { model.rescan() }
                    .keyboardShortcut("r")
                    .disabled(model.result == nil || model.isScanning)
            }
        }
    }
}
