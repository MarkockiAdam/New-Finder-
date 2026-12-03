import AppKit
import SwiftUI

struct Sidebar: View {
    let browser: Browser
    @State private var volumes = Volume.mounted()

    private let favorites: [(name: String, symbol: String, url: URL)] = [
        ("Home", "house", .homeDirectory),
        ("Desktop", "menubar.dock.rectangle", .desktopDirectory),
        ("Documents", "doc", .documentsDirectory),
        ("Downloads", "arrow.down.circle", .downloadsDirectory),
        ("Applications", "square.grid.2x2", URL(filePath: "/Applications")),
    ]

    var body: some View {
        List(selection: selection) {
            Section("Favorites") {
                ForEach(favorites, id: \.url.path) { place in
                    Label(place.name, systemImage: place.symbol)
                        .tag(place.url.path as String?)
                }
            }
            Section("Locations") {
                ForEach(volumes) { volume in
                    Label {
                        HStack {
                            Text(volume.name)
                            Spacer()
                            if let free = volume.free {
                                Text(free.formatted(.byteCount(style: .file)))
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .help("Available")
                            }
                        }
                    } icon: {
                        Image(systemName: volume.isInternal ? "internaldrive" : "externaldrive")
                    }
                    .tag(volume.url.path as String?)
                    .contextMenu {
                        if volume.isEjectable {
                            Button("Eject “\(volume.name)”") { browser.eject(volume.url) }
                        }
                    }
                }
            }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)) { _ in
            volumes = Volume.mounted()
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)) { _ in
            volumes = Volume.mounted()
        }
    }

    /// The sidebar highlights where you are, and clicking a row takes you there.
    private var selection: Binding<String?> {
        Binding(
            get: { browser.folder.path },
            set: { path in if let path { browser.go(to: URL(filePath: path)) } }
        )
    }
}

struct Volume: Identifiable {
    let url: URL
    let name: String
    let free: Int64?
    let isInternal: Bool
    let isEjectable: Bool

    var id: String { url.path }

    static func mounted() -> [Volume] {
        let keys: [URLResourceKey] = [
            .volumeLocalizedNameKey, .volumeAvailableCapacityForImportantUsageKey, .volumeIsInternalKey, .volumeIsEjectableKey,
        ]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        // macOS mounts its own internals (Cryptexes, Preboot) under /System/Volumes; they aren't the user's disks.
        return urls.filter { !$0.path.hasPrefix("/System/Volumes/") }.map { url in
            let values = try? url.resourceValues(forKeys: Set(keys))
            return Volume(
                url: url,
                name: values?.volumeLocalizedName ?? url.lastPathComponent,
                free: values?.volumeAvailableCapacityForImportantUsage,
                isInternal: values?.volumeIsInternal ?? false,
                isEjectable: values?.volumeIsEjectable ?? false
            )
        }
    }
}
