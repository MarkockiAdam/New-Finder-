import Foundation

/// One row in the list: a file or folder, from a directory listing or a Spotlight result.
public struct FileItem: Identifiable, Hashable, Sendable {
    public let url: URL
    public let name: String
    /// Navigable folder. Packages such as apps count as files: they open instead.
    public let isFolder: Bool
    /// Bytes, or -1 for folders and packages so they sort together.
    public let size: Int64
    public let modified: Date
    public let kind: String

    public init(url: URL, name: String, isFolder: Bool, size: Int64, modified: Date, kind: String) {
        self.url = url
        self.name = name
        self.isFolder = isFolder
        self.size = size
        self.modified = modified
        self.kind = kind
    }

    /// The path, not the URL: folder URLs may or may not end in "/", paths never do.
    public var id: String { url.path }

    public var sizeText: String { size < 0 ? "—" : size.formatted(.byteCount(style: .file)) }
    public var parentPath: String { Paths.parent(of: url.path) }

    /// Folders first, then the chosen column order. No order keeps the incoming one (Spotlight's ranking).
    public static func arrange(_ items: [FileItem], by order: [KeyPathComparator<FileItem>]) -> [FileItem] {
        let sorted = order.isEmpty ? items : items.sorted(using: order)
        return sorted.filter(\.isFolder) + sorted.filter { !$0.isFolder }
    }
}
