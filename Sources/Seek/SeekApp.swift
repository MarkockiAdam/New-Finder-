import AppKit
import SwiftUI

@main
struct SeekApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 760, minHeight: 440)
        }
        .commands {
            SidebarCommands()
            BrowserCommands()
        }
    }
}

/// Run straight from `swift run`, the app has no bundle; this makes it a normal, focused, Dock app.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }
}

extension FocusedValues {
    @Entry var browser: Browser?
}

struct BrowserCommands: Commands {
    @FocusedValue(\.browser) private var browser

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("New Folder") { browser?.newFolder() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button("Open") { browser?.openSelection() }
                .keyboardShortcut(.downArrow)
            Divider()
            Button("Rename…") { browser?.beginRename() }
            Button("Copy Path") { browser?.copyPaths() }
                .keyboardShortcut("c", modifiers: [.command, .option])
            Button("Move to Trash") { browser?.trash() }
                .keyboardShortcut(.delete)
        }

        CommandGroup(after: .sidebar) {
            Button(browser?.showPreview == true ? "Hide Preview" : "Show Preview") { browser?.showPreview.toggle() }
                .keyboardShortcut("p", modifiers: [.command, .shift])
            Button(browser?.showHidden == true ? "Hide Hidden Files" : "Show Hidden Files") { browser?.showHidden.toggle() }
                .keyboardShortcut(".", modifiers: [.command, .shift])
            Button("Refresh") { browser?.reload() }
                .keyboardShortcut("r")
            Divider()
        }

        CommandMenu("Go") {
            Button("Back") { browser?.goBack() }
                .keyboardShortcut("[")
                .disabled(browser?.canGoBack != true)
            Button("Forward") { browser?.goForward() }
                .keyboardShortcut("]")
                .disabled(browser?.canGoForward != true)
            Button("Enclosing Folder") { browser?.goUp() }
                .keyboardShortcut(.upArrow)
            Divider()
            Button("Home") { browser?.go(to: .homeDirectory) }
                .keyboardShortcut("h", modifiers: [.command, .shift])
            Button("Desktop") { browser?.go(to: .desktopDirectory) }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            Button("Downloads") { browser?.go(to: .downloadsDirectory) }
                .keyboardShortcut("l", modifiers: [.command, .option])
            Button("Applications") { browser?.go(to: URL(filePath: "/Applications")) }
                .keyboardShortcut("a", modifiers: [.command, .shift])
            Divider()
            Button("Go to Folder…") { browser?.showGoTo = true }
                .keyboardShortcut("g", modifiers: [.command, .shift])
        }
    }
}
