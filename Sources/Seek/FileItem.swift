import Foundation

/// One row in the list: a file or folder, from a directory listing or a Spotlight result.
struct FileItem: Identifiable, Hashable {
    let url: URL
    let name: String
    /// Navigable folder. Packages such as apps count as files: they open instead.
    let isFolder: Bool
    /// Bytes, or -1 for folders and packages so they sort together.
    let size: Int64
    let modified: Date
    let kind: String

    /// The path, not the URL: folder URLs may or may not end in "/", paths never do.
    var id: String { url.path }

    var sizeText: String { size < 0 ? "—" : size.formatted(.byteCount(style: .file)) }
    var parentPath: String { url.deletingLastPathComponent().path }
}

extension FileItem {
    static let resourceKeys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey, .localizedTypeDescriptionKey,
    ]

    init(url: URL) {
        let values = try? url.resourceValues(forKeys: Set(Self.resourceKeys))
        let isDirectory = values?.isDirectory ?? false
        self.init(
            url: url,
            name: url.lastPathComponent,
            isFolder: isDirectory && !(values?.isPackage ?? false),
            size: isDirectory ? -1 : Int64(values?.fileSize ?? 0),
            modified: values?.contentModificationDate ?? .distantPast,
            kind: values?.localizedTypeDescription ?? ""
        )
    }

    init?(metadata item: NSMetadataItem) {
        guard let path = item.value(forAttribute: NSMetadataItemPathKey) as? String else { return nil }
        let types = item.value(forAttribute: NSMetadataItemContentTypeTreeKey) as? [String] ?? []
        let isDirectory = types.contains("public.folder")
        self.init(
            url: URL(filePath: path),
            name: item.value(forAttribute: NSMetadataItemFSNameKey) as? String ?? (path as NSString).lastPathComponent,
            isFolder: isDirectory && !types.contains("com.apple.package"),
            size: isDirectory ? -1 : (item.value(forAttribute: NSMetadataItemFSSizeKey) as? NSNumber)?.int64Value ?? 0,
            modified: item.value(forAttribute: NSMetadataItemFSContentChangeDateKey) as? Date ?? .distantPast,
            kind: item.value(forAttribute: NSMetadataItemKindKey) as? String ?? ""
        )
    }
}
