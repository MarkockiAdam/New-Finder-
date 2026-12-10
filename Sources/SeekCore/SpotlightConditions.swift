import Foundation

/// One Spotlight test, such as "size is at least 1 MB". The app turns these into NSPredicates.
public struct SpotlightCondition: Equatable, Sendable {
    public enum Comparison: String, Sendable {
        case like = "LIKE[cd]"
        case likeCaseInsensitive = "LIKE[c]"
        case contains = "CONTAINS[cd]"
        case equals = "=="
        case atLeast = ">="
        case atMost = "<="
    }

    public enum Value: Equatable, Sendable {
        case text(String)
        case number(Int64)
        case date(Date)
    }

    public let attribute: String
    public let comparison: Comparison
    public let value: Value

    public init(_ attribute: String, _ comparison: Comparison, _ value: Value) {
        self.attribute = attribute
        self.comparison = comparison
        self.value = value
    }
}

extension SearchQuery {
    /// Every group must match; inside a group, any one condition is enough. No group is ever empty.
    public var spotlightConditions: [[SpotlightCondition]] {
        var groups: [[SpotlightCondition]] = terms.map { [SpotlightCondition("kMDItemFSName", .like, .text("*\($0)*"))] }
        groups += contentTerms.map { [SpotlightCondition("kMDItemTextContent", .contains, .text($0))] }
        if !kinds.isEmpty {
            groups.append(kinds.flatMap(\.contentTypes).map { SpotlightCondition("kMDItemContentTypeTree", .equals, .text($0)) })
        }
        if !extensions.isEmpty {
            groups.append(extensions.map { SpotlightCondition("kMDItemFSName", .likeCaseInsensitive, .text("*.\($0)")) })
        }
        if let minSize { groups.append([SpotlightCondition("kMDItemFSSize", .atLeast, .number(minSize))]) }
        if let maxSize { groups.append([SpotlightCondition("kMDItemFSSize", .atMost, .number(maxSize))]) }
        if let modifiedSince { groups.append([SpotlightCondition("kMDItemFSContentChangeDate", .atLeast, .date(modifiedSince))]) }
        return groups
    }
}
