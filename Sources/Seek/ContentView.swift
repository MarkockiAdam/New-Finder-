import AppKit
import SeekCore
import SwiftUI

struct ContentView: View {
    @State private var browser = Browser()
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        NavigationSplitView {
            Sidebar(browser: browser)
                .navigationSplitViewColumnWidth(min: 170, ideal: 200, max: 280)
        } detail: {
            FileList(browser: browser)
                .inspector(isPresented: $browser.showPreview) {
                    PreviewPane(item: browser.selectedItems.first)
                        .inspectorColumnWidth(min: 240, ideal: 300, max: 480)
                }
        }
        .navigationTitle(browser.isSearching ? "Search" : browser.folderName)
        .searchable(text: $browser.searchText, placement: .toolbar, prompt: "Search this Mac")
        .searchScopes($browser.scope) {
            Text("This Mac").tag(SearchScope.thisMac)
            Text("“\(browser.folderName)”").tag(SearchScope.folder)
        }
        .searchSuggestions { SearchSuggestions(text: browser.searchText) }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button("Back", systemImage: "chevron.left", action: { browser.goBack() })
                    .disabled(!browser.canGoBack)
                Button("Forward", systemImage: "chevron.right", action: { browser.goForward() })
                    .disabled(!browser.canGoForward)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Preview", systemImage: "sidebar.right") { browser.showPreview.toggle() }
                    .help("Show or hide the preview (Space)")
            }
        }
        .focusedSceneValue(\.browser, browser)
        .onAppear {
            MacIntegration.browser = browser
            if UserDefaults.standard.bool(forKey: "settings") { openSettings() }  // CI screenshots the Settings window
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            browser.reload()  // pick up changes made in other apps
        }
        .sheet(isPresented: $browser.showGoTo) { GoToFolder(browser: browser) }
        .alert("Rename", isPresented: Binding(get: { browser.renaming != nil }, set: { if !$0 { browser.renaming = nil } })) {
            TextField("Name", text: $browser.renameDraft)
            Button("Rename") { browser.commitRename() }
                .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        }
        .alert("Something went wrong", isPresented: Binding(get: { browser.alert != nil }, set: { if !$0 { browser.alert = nil } })) {
            Button("OK") {}
        } message: {
            Text(browser.alert ?? "")
        }
    }
}

/// Teaches the filter syntax right where people type, then gets out of the way.
private struct SearchSuggestions: View {
    let text: String

    private let filters = [
        ("kind:image", "Photos and pictures"),
        ("kind:pdf", "PDF documents"),
        ("kind:folder", "Folders only"),
        ("modified:7d", "Changed in the last week"),
        ("size:>100mb", "Bigger than 100 MB"),
        ("ext:zip", "By file extension"),
        ("text:", "Words inside documents"),
        ("in:~/Documents", "Only inside a folder"),
    ]

    var body: some View {
        if text.isEmpty || text.hasSuffix(" ") {
            ForEach(filters, id: \.0) { token, hint in
                HStack {
                    Text(token).monospaced()
                    Spacer()
                    Text(hint).foregroundStyle(.secondary)
                }
                .searchCompletion(text + token + (token.hasSuffix(":") ? "" : " "))
            }
        }
    }
}

private struct GoToFolder: View {
    let browser: Browser
    @State private var path = ""
    @State private var notFound = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Go to Folder").font(.headline)
            TextField("~/Documents", text: $path)
                .textFieldStyle(.roundedBorder)
                .monospaced()
                .frame(width: 380)
                .onSubmit(go)
                .onChange(of: path) { notFound = false }
            if notFound {
                Text("There’s no file or folder at that path.")
                    .font(.callout)
                    .foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Go", action: go)
                    .keyboardShortcut(.defaultAction)
                    .disabled(path.isEmpty)
            }
        }
        .padding(20)
    }

    private func go() {
        if browser.goTo(path: path) { dismiss() } else { notFound = true }
    }
}
