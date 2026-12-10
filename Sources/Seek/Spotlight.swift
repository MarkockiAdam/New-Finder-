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
        func group(_ predicates: [NSPredicate], or: Bool) -> NSPredicate {
            if predicates.count == 1 { return predicates[0] }
            return or ? NSCompoundPredicate(orPredicateWithSubpredicates: predicates)
                : NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        }
        return group(search.spotlightConditions.map { group($0.map(nsPredicate), or: true) }, or: false)
    }

    private static func nsPredicate(_ condition: SpotlightCondition) -> NSPredicate {
        let value: CVarArg = switch condition.value {
        case .text(let text): text as NSString
        case .number(let number): NSNumber(value: number)
        case .date(let date): date as NSDate
        }
        return NSPredicate(format: "%K \(condition.comparison.rawValue) %@", condition.attribute, value)
    }
}
