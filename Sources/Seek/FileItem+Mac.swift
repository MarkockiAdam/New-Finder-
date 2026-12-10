import Foundation
import SeekCore

/// Building rows from the file system and from Spotlight, which only exist on macOS.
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
