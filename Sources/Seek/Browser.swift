import AppKit
import Observation
import SeekCore

enum SearchScope: Hashable {
    case thisMac, folder
}

/// Everything one window knows: where you are, what you see, and what you can do to it.
@MainActor
@Observable
final class Browser {
    private(set) var folder = URL.homeDirectory
    private(set) var folderItems: [FileItem] = []
    private(set) var searchResults: [FileItem] = []
    private(set) var isGathering = false
    private(set) var loadError: String?
    private(set) var freeSpace: Int64?
    private var back: [URL] = []
    private var forward: [URL] = []

    var selection = Set<FileItem.ID>()
    var showPreview = false
    var showGoTo = false
    var showHidden = false { didSet { reload() } }
    var searchText = "" { didSet { runSearch() } }
    var scope = SearchScope.thisMac { didSet { runSearch() } }
    var folderSort = [KeyPathComparator(\FileItem.name, comparator: .localizedStandard)]
    var searchSort: [KeyPathComparator<FileItem>] = []  // empty keeps Spotlight's most-recently-used order
    var renaming: FileItem?
    var renameDraft = ""
    var alert: String?

    @ObservationIgnored private let spotlight = Spotlight()

    init() {
        spotlight.onResults = { [weak self] items, isGathering in
            self?.searchResults = items
            self?.isGathering = isGathering
        }
        spotlight.onError = { [weak self] message in self?.alert = message }
        // Launch arguments (`-folder ~/x -select a.txt -preview YES -search kind:pdf`) let CI open a scene to screenshot.
        let launch = UserDefaults.standard
        if let path = launch.string(forKey: "folder") { folder = URL(filePath: NSString(string: path).expandingTildeInPath) }
        reload()
        if let name = launch.string(forKey: "select") { selection = [folder.appending(path: name).path] }
        showPreview = launch.bool(forKey: "preview")
        searchText = launch.string(forKey: "search") ?? ""  // @Observable runs didSet even here, starting the search
        reveal(MacIntegration.pendingReveal)  // files another app asked us to show before this window existed
        MacIntegration.pendingReveal = []
    }

    // MARK: What the list shows

    var isSearching: Bool { !searchText.trimmingCharacters(in: .whitespaces).isEmpty }

    var sortOrder: [KeyPathComparator<FileItem>] {
        get { isSearching ? searchSort : folderSort }
        set { if isSearching { searchSort = newValue } else { folderSort = newValue } }
    }

    /// Folders first, then the chosen column order.
    var items: [FileItem] {
        let sorted = (isSearching ? searchResults : folderItems).sorted(using: sortOrder)
        return sorted.filter(\.isFolder) + sorted.filter { !$0.isFolder }
    }

    var selectedItems: [FileItem] { items.filter { selection.contains($0.id) } }
    var folderName: String { FileManager.default.displayName(atPath: folder.path) }
    var canGoBack: Bool { !back.isEmpty }
    var canGoForward: Bool { !forward.isEmpty }

    func reload() {
        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: FileItem.resourceKeys,
                options: showHidden ? [] : [.skipsHiddenFiles]
            )
            // shortcut: lists on the main thread; move to a background task if huge folders stutter.
            folderItems = urls.map(FileItem.init(url:))
            loadError = nil
        } catch {
            folderItems = []
            loadError = error.localizedDescription
        }
        freeSpace = try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage
    }

    private func runSearch() {
        let query = SearchQuery(searchText)
        guard query.hasCriteria else {
            spotlight.stop()
            searchResults = []
            isGathering = false
            return
        }
        let place = query.folder.map { URL(filePath: $0) } ?? (scope == .folder ? folder : nil)
        spotlight.search(query, in: place)
    }

    // MARK: Moving around

    func go(to url: URL) {
        guard url.path != folder.path else { return }
        back.append(folder)
        forward.removeAll()
        show(url)
    }

    func goBack() {
        guard let url = back.popLast() else { return }
        forward.append(folder)
        show(url)
    }

    func goForward() {
        guard let url = forward.popLast() else { return }
        back.append(folder)
        show(url)
    }

    func goUp() {
        let child = folder
        guard child.pathComponents.count > 1 else { return }
        go(to: child.deletingLastPathComponent())
        selection = [child.path]  // land on the folder you came from, like Finder
    }

    /// Accepts "~/Downloads", a folder, or a file (which opens its folder and selects it).
    func goTo(path: String) -> Bool {
        let url = URL(filePath: NSString(string: path.trimmingCharacters(in: .whitespaces)).expandingTildeInPath)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return false }
        if isDirectory.boolValue {
            go(to: url)
        } else {
            go(to: url.deletingLastPathComponent())
            selection = [url.path]
        }
        return true
    }

    private func show(_ url: URL) {
        folder = url
        searchText = ""
        selection = []
        reload()
    }

    // MARK: Acting on files

    func open(_ ids: Set<FileItem.ID>) {
        let chosen = items.filter { ids.contains($0.id) }
        if chosen.count == 1, let only = chosen.first, only.isFolder {
            go(to: only.url)
        } else {
            chosen.filter { !$0.isFolder }.forEach { NSWorkspace.shared.open($0.url) }
        }
    }

    func openSelection() { open(selection) }

    /// Opens a folder, or the folder holding these files with them selected. "Show in Finder" from other apps lands here.
    func reveal(_ urls: [URL]) {
        guard let first = urls.first else { return }
        if urls.count == 1, FileItem(url: first).isFolder {
            go(to: first)
        } else {
            go(to: first.deletingLastPathComponent())
            selection = Set(urls.map(\.path))
        }
    }

    /// Always the real Finder: the system "reveal" call would come straight back to Seek when Seek is the default.
    /// shortcut: opens the enclosing folders without selecting the items; script Finder if people want the selection.
    func showInFinder(_ ids: Set<FileItem.ID>) {
        let folders = Set(ids.map { URL(filePath: $0).deletingLastPathComponent() })
        NSWorkspace.shared.open(Array(folders), withApplicationAt: MacIntegration.finderURL,
                                configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }

    func openInTerminal(_ url: URL) {
        let terminal = URL(filePath: "/System/Applications/Utilities/Terminal.app")
        NSWorkspace.shared.open([url], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }

    func copyPaths(_ ids: Set<FileItem.ID>? = nil) {
        let paths = (ids ?? selection).sorted()
        guard !paths.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(paths.joined(separator: "\n"), forType: .string)
    }

    func trash(_ ids: Set<FileItem.ID>? = nil) {
        // ⌘⌫ is also "delete to line start" in the search field; never trash while the user is typing.
        if ids == nil, NSApp.keyWindow?.firstResponder is NSText { return }
        let urls = (ids ?? selection).map { URL(filePath: $0) }
        guard !urls.isEmpty else { return }
        Task {
            do {
                _ = try await NSWorkspace.shared.recycle(urls)
            } catch {
                alert = error.localizedDescription
            }
            selection.subtract(urls.map(\.path))
            reload()
        }
    }

    func newFolder() {
        searchText = ""
        var url = folder.appending(path: "untitled folder")
        var number = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appending(path: "untitled folder \(number)")
            number += 1
        }
        guard perform({ try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false) })
        else { return }
        selection = [url.path]
        beginRename()
    }

    func beginRename() {
        guard let item = selectedItems.first else { return }
        renameDraft = item.name
        renaming = item
    }

    func commitRename() {
        guard let item = renaming else { return }
        renaming = nil
        let name = renameDraft.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, name != item.name else { return }
        guard !name.contains("/") else {
            alert = "A name can’t contain “/”."
            return
        }
        let target = item.url.deletingLastPathComponent().appending(path: name)
        if perform({ try FileManager.default.moveItem(at: item.url, to: target) }) {
            selection = [target.path]
        }
    }

    func eject(_ url: URL) {
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: url)
            if folder.path.hasPrefix(url.path) { go(to: .homeDirectory) }
        } catch {
            alert = error.localizedDescription
        }
    }

    @discardableResult
    private func perform(_ work: () throws -> Void) -> Bool {
        defer { reload() }
        do {
            try work()
            return true
        } catch {
            alert = error.localizedDescription
            return false
        }
    }
}
