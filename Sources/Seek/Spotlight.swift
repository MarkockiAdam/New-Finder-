import Foundation
import SeekCore
import SeekObjC

/// Live Spotlight search across every indexed disk, or inside one folder.
@MainActor
final class Spotlight {
    /// shortcut: shows the first 2,000 matches only; page through results if people need more.
    static let limit = 2_000

    var onResults: (_ items: [FileItem], _ isGathering: Bool) -> Void = { _, _ in }
    var onError: (_ message: String) -> Void = { _ in }

    private var query: NSMetadataQuery?
    private var observers: [NSObjectProtocol] = []

    /// A fresh query per search, so no state carries over from the last one.
    func search(_ search: SearchQuery, in folder: URL?) {
        stop()
        let query = NSMetadataQuery()
        // NSMetadataQuery raises Objective-C exceptions on input it dislikes; report them instead of crashing.
        if let exception = SeekCatchException({
            query.predicate = Self.predicate(for: search)
            if let folder {
                query.searchScopes = [folder]
            } else {
                query.searchScopes = [NSMetadataQueryLocalComputerScope]
            }
            // Most recently used first: the best guess at "the file I meant" until the user picks a column.
            query.sortDescriptors = [NSSortDescriptor(key: "kMDItemLastUsedDate", ascending: false)]
        }) {
            let message = "Spotlight couldn’t run this search: \(exception.reason ?? exception.name.rawValue)"
            FileHandle.standardError.write(Data((message + "\n").utf8))
            onResults([], false)
            onError(message)
            return
        }
        observers = [Notification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate].map { name in
            NotificationCenter.default.addObserver(forName: name, object: query, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.publish() }
            }
        }
        self.query = query
        onResults([], true)
        query.start()
    }

    func stop() {
        query?.stop()
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
        query = nil
    }

    private func publish() {
        guard let query else { return }
        query.disableUpdates()
        defer { query.enableUpdates() }
        let count = min(query.resultCount, Self.limit)
        let items = (0..<count).compactMap { (query.result(at: $0) as? NSMetadataItem).flatMap(FileItem.init(metadata:)) }
        onResults(items, query.isGathering)
    }

    static func predicate(for search: SearchQuery) -> NSPredicate {
        // NSMetadataQuery rejects AND/OR groups holding a single predicate, so unwrap those.
        func any(_ predicates: [NSPredicate]) -> NSPredicate {
            predicates.count == 1 ? predicates[0] : NSCompoundPredicate(orPredicateWithSubpredicates: predicates)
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
        return all.count == 1 ? all[0] : NSCompoundPredicate(andPredicateWithSubpredicates: all)
    }
}
