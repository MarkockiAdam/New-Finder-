import Foundation
import SeekCore

/// Live Spotlight search across every indexed disk, or inside one folder.
@MainActor
final class Spotlight {
    /// shortcut: shows the first 2,000 matches only; page through results if people need more.
    static let limit = 2_000

    var onResults: (_ items: [FileItem], _ isGathering: Bool) -> Void = { _, _ in }

    private let query = NSMetadataQuery()

    init() {
        // Most recently used first: the best guess at "the file I meant" until the user picks a column.
        query.sortDescriptors = [NSSortDescriptor(key: "kMDItemLastUsedDate", ascending: false)]
        // Lives as long as its window's Browser, so the observers are never removed.
        for name in [Notification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
            _ = NotificationCenter.default.addObserver(forName: name, object: query, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.publish() }
            }
        }
    }

    func search(_ search: SearchQuery, in folder: URL?) {
        query.stop()
        query.predicate = Self.predicate(for: search)
        if let folder {
            query.searchScopes = [folder]
        } else {
            query.searchScopes = [NSMetadataQueryLocalComputerScope]
        }
        query.start()
        onResults([], true)
    }

    func stop() {
        query.stop()
    }

    private func publish() {
        query.disableUpdates()
        defer { query.enableUpdates() }
        let count = min(query.resultCount, Self.limit)
        let items = (0..<count).compactMap { (query.result(at: $0) as? NSMetadataItem).flatMap(FileItem.init(metadata:)) }
        onResults(items, query.isGathering)
    }

    static func predicate(for search: SearchQuery) -> NSPredicate {
        func any(_ predicates: [NSPredicate]) -> NSPredicate {
            NSCompoundPredicate(orPredicateWithSubpredicates: predicates)
        }
        var all: [NSPredicate] = search.terms.map {
            NSPredicate(format: "%K LIKE[cd] %@", NSMetadataItemFSNameKey, "*\($0)*")
        }
        all += search.contentTerms.map { NSPredicate(format: "%K CONTAINS[cd] %@", "kMDItemTextContent", $0) }
        if !search.kinds.isEmpty {
            all.append(any(search.kinds.flatMap(\.contentTypes).map {
                NSPredicate(format: "%K == %@", NSMetadataItemContentTypeTreeKey, $0)
            }))
        }
        if !search.extensions.isEmpty {
            all.append(any(search.extensions.map {
                NSPredicate(format: "%K LIKE[c] %@", NSMetadataItemFSNameKey, "*.\($0)")
            }))
        }
        if let min = search.minSize {
            all.append(NSPredicate(format: "%K >= %@", NSMetadataItemFSSizeKey, NSNumber(value: min)))
        }
        if let max = search.maxSize {
            all.append(NSPredicate(format: "%K <= %@", NSMetadataItemFSSizeKey, NSNumber(value: max)))
        }
        if let since = search.modifiedSince {
            all.append(NSPredicate(format: "%K >= %@", NSMetadataItemFSContentChangeDateKey, since as NSDate))
        }
        return NSCompoundPredicate(andPredicateWithSubpredicates: all)
    }
}
