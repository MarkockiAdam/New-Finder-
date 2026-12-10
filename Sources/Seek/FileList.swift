import AppKit
import SwiftUI

struct FileList: View {
    @Bindable var browser: Browser

    var body: some View {
        Table(of: FileItem.self, selection: $browser.selection, sortOrder: $browser.sortOrder) {
            TableColumn("Name", value: \.name) { item in
                NameCell(item: item, showsLocation: browser.isSearching)
            }
            .width(min: 200, ideal: 340)
            TableColumn("Date Modified", value: \.modified) { item in
                Text(item.modified, format: .dateTime.day().month(.abbreviated).year().hour().minute())
                    .foregroundStyle(.secondary)
            }
            .width(min: 120, ideal: 170)
            TableColumn("Size", value: \.size) { item in
                Text(item.sizeText)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 60, ideal: 80)
            TableColumn("Kind", value: \.kind) { item in
                Text(item.kind).foregroundStyle(.secondary)
            }
            .width(min: 80, ideal: 140)
        } rows: {
            ForEach(browser.items) { item in
                TableRow(item).draggable(item.url)
            }
        }
        .contextMenu(forSelectionType: FileItem.ID.self) { ids in
            menu(for: ids)
        } primaryAction: { ids in
            browser.open(ids)  // double-click or Return
        }
        .onKeyPress(.space) {
            browser.showPreview.toggle()
            return .handled
        }
        .overlay { emptyState }
        .safeAreaInset(edge: .bottom, spacing: 0) { PathBar(browser: browser) }
    }

    @ViewBuilder
    private func menu(for ids: Set<FileItem.ID>) -> some View {
        if ids.isEmpty {
            Button("New Folder") { browser.newFolder() }
            Button("Open in Terminal") { browser.openInTerminal(browser.folder) }
            Button("Copy Path") { browser.copyPaths([browser.folder.path]) }
        } else {
            Button("Open") { browser.open(ids) }
            if ids.count == 1, let item = browser.items.first(where: { ids.contains($0.id) }) {
                Button("Open in Terminal") {
                    browser.openInTerminal(item.isFolder ? item.url : item.url.deletingLastPathComponent())
                }
            }
            Button("Show in Finder") { browser.showInFinder(ids) }
            Button("Copy Path") { browser.copyPaths(ids) }
            Divider()
            if ids.count == 1 {
                Button("Rename…") {
                    browser.selection = ids
                    browser.beginRename()
                }
            }
            Button("Move to Trash") { browser.trash(ids) }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if browser.isSearching {
            if browser.items.isEmpty && !browser.isGathering {
                ContentUnavailableView.search(text: browser.searchText)
            }
        } else if let error = browser.loadError {
            ContentUnavailableView("Can’t Open This Folder", systemImage: "lock", description: Text(error))
        } else if browser.items.isEmpty {
            ContentUnavailableView("Empty Folder", systemImage: "folder")
        }
    }
}

private struct NameCell: View {
    let item: FileItem
    let showsLocation: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .frame(width: 16, height: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).lineLimit(1)
                if showsLocation {
                    // Search results come from everywhere, so say where each one lives.
                    Text(item.parentPath.replacingOccurrences(of: URL.homeDirectory.path, with: "~"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
        }
    }
}

/// The folder path as clickable crumbs, plus a quiet status line.
private struct PathBar: View {
    let browser: Browser

    var body: some View {
        HStack(spacing: 2) {
            if browser.isSearching {
                if browser.isGathering { ProgressView().controlSize(.mini) }
                Text(searchStatus)
            } else {
                ForEach(ancestors, id: \.path) { url in
                    Crumb(url: url, isCurrent: url.path == browser.folder.path) { browser.go(to: url) }
                    if url.path != browser.folder.path {
                        Image(systemName: "chevron.compact.right").foregroundStyle(.tertiary)
                    }
                }
                Spacer(minLength: 12)
                Text(folderStatus)
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .background(.bar)
    }

    private var ancestors: [URL] {
        var urls = [browser.folder]
        while let first = urls.first, first.pathComponents.count > 1 {
            urls.insert(first.deletingLastPathComponent(), at: 0)
        }
        return urls
    }

    private var folderStatus: String {
        let count = browser.items.count
        let items = count == 1 ? "1 item" : "\(count.formatted()) items"
        guard let free = browser.freeSpace else { return items }
        return "\(items), \(free.formatted(.byteCount(style: .file))) available"
    }

    private var searchStatus: String {
        let count = browser.items.count
        if browser.isGathering && count == 0 { return "Searching…" }
        if count >= Spotlight.limit { return "Showing the first \(count.formatted()) results" }
        return count == 1 ? "1 result" : "\(count.formatted()) results"
    }
}

private struct Crumb: View {
    let url: URL
    let isCurrent: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(FileManager.default.displayName(atPath: url.path))
                .foregroundStyle(isCurrent ? .primary : .secondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(.primary.opacity(isHovered ? 0.08 : 0), in: .rect(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
