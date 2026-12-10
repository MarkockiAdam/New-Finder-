import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Making Seek the Mac's file browser and getting Finder out of the way. Everything here can be switched back.
/// Finder's Dock icon itself can't be removed: macOS requires it unless System Integrity Protection is off.
@MainActor
enum MacIntegration {
    static let finderURL = URL(filePath: "/System/Library/CoreServices/Finder.app")
    private static let fileViewerKey = "NSFileViewer" as CFString

    /// The window that receives "Show in Finder" requests from other apps.
    /// shortcut: the most recently opened window; track the key window if people juggle several.
    static weak var browser: Browser?
    /// Requests that arrived before any window existed, e.g. when they launched Seek.
    static var pendingReveal: [URL] = []

    static func reveal(_ urls: [URL]) {
        if let browser {
            browser.reveal(urls)
            NSApp.activate()
        } else {
            pendingReveal = urls
        }
    }

    // MARK: Default file browser

    /// Apps' "Show in Finder" asks the file viewer named by the global NSFileViewer setting (Path Finder uses the same).
    static var isDefaultBrowser: Bool {
        guard let id = Bundle.main.bundleIdentifier else { return false }
        return CFPreferencesCopyAppValue(fileViewerKey, kCFPreferencesAnyApplication) as? String == id
    }

    static func setDefaultBrowser(_ on: Bool) async throws {
        guard let id = Bundle.main.bundleIdentifier else { throw IntegrationError.notBundled }
        let value: CFPropertyList? = on ? id as CFString : nil
        CFPreferencesSetValue(fileViewerKey, value, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        // Opening a folder from other apps goes to whichever app handles the folder type.
        try await NSWorkspace.shared.setDefaultApplication(at: on ? Bundle.main.bundleURL : finderURL, toOpen: .folder)
    }

    // MARK: Finder

    static let quitFinderKey = "quitFinder"

    static func quitFinder() {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").forEach { $0.terminate() }
    }

    static func launchFinder() {
        NSWorkspace.shared.open(finderURL)
    }
}

enum IntegrationError: LocalizedError {
    case notBundled

    var errorDescription: String? { "Open Seek.app, not the bare program, to change this." }
}

struct SettingsView: View {
    @AppStorage(MacIntegration.quitFinderKey) private var quitFinder = false
    @State private var isDefaultBrowser = MacIntegration.isDefaultBrowser
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                Toggle(isOn: defaultBrowser) {
                    Text("Use Seek as the default file browser")
                    Text("“Show in Finder” in other apps, and opening folders, will use Seek.")
                }
                Toggle(isOn: $quitFinder) {
                    Text("Quit Finder while Seek is open")
                    Text("Desktop icons hide until Seek quits. Finder’s Dock icon stays: macOS requires it.")
                }
            }
            if let error {
                Text(error).foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize()
        .onChange(of: quitFinder) { _, quit in
            if quit { MacIntegration.quitFinder() } else { MacIntegration.launchFinder() }
        }
    }

    private var defaultBrowser: Binding<Bool> {
        Binding(
            get: { isDefaultBrowser },
            set: { on in
                Task {
                    do {
                        try await MacIntegration.setDefaultBrowser(on)
                        error = nil
                    } catch {
                        self.error = error.localizedDescription
                    }
                    isDefaultBrowser = MacIntegration.isDefaultBrowser  // show what actually happened
                }
            }
        )
    }
}
