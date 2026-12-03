import Foundation

/// What the user typed into the search field, parsed into filters.
///
/// Plain words match file names. `key:value` tokens narrow the search:
/// `kind:image`, `ext:pdf,png`, `size:>10mb`, `modified:7d`, `in:~/Documents`, `text:invoice`.
/// Quotes keep spaces together: `"tax return"`, `in:"~/My Files"`.
public struct SearchQuery: Equatable, Sendable {
    public var terms: [String] = []
    public var contentTerms: [String] = []
    public var kinds: [Kind] = []
    public var extensions: [String] = []
    public var minSize: Int64?
    public var maxSize: Int64?
    public var modifiedSince: Date?
    public var folder: String?

    /// `in:` alone is not a search; it only says where to look.
    public var hasCriteria: Bool {
        !terms.isEmpty || !contentTerms.isEmpty || !kinds.isEmpty || !extensions.isEmpty
            || minSize != nil || maxSize != nil || modifiedSince != nil
    }

    public init(_ text: String, now: Date = .now, calendar: Calendar = .current) {
        for token in Self.tokens(text) {
            guard let colon = token.firstIndex(of: ":") else {
                terms.append(token)
                continue
            }
            let key = token[..<colon].lowercased()
            let value = String(token[token.index(after: colon)...])
            guard Self.keys.contains(key) else {
                terms.append(token)
                continue
            }
            guard !value.isEmpty else { continue }  // half-typed "kind:" while the user is still typing

            switch key {
            case "kind":
                if let kind = Kind(name: value) { kinds.append(kind) } else { terms.append(value) }
            case "ext":
                extensions += value.split(separator: ",").map {
                    $0.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ". "))
                }.filter { !$0.isEmpty }
            case "size":
                if value.hasPrefix("<") {
                    maxSize = Self.bytes(value.trimmingCharacters(in: CharacterSet(charactersIn: "<=")))
                } else {
                    minSize = Self.bytes(value.trimmingCharacters(in: CharacterSet(charactersIn: ">=")))
                }
            case "modified":
                modifiedSince = Self.since(value.lowercased(), now: now, calendar: calendar)
            case "in":
                folder = NSString(string: value).expandingTildeInPath
            case "text":
                contentTerms.append(value)
            default:
                break
            }
        }
    }

    static let keys: Set<String> = ["kind", "ext", "size", "modified", "in", "text"]

    /// Splits on whitespace, keeping quoted runs together and dropping the quotes.
    static func tokens(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var quoted = false
        for char in text {
            if char == "\"" {
                quoted.toggle()
            } else if char.isWhitespace && !quoted {
                if !current.isEmpty { tokens.append(current) }
                current = ""
            } else {
                current.append(char)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    /// "10mb" → 10_000_000. Decimal units, like Finder.
    static func bytes(_ text: String) -> Int64? {
        let text = text.lowercased()
        let units: [(String, Double)] = [("tb", 1e12), ("gb", 1e9), ("mb", 1e6), ("kb", 1e3), ("b", 1)]
        for (unit, multiplier) in units where text.hasSuffix(unit) {
            return Double(text.dropLast(unit.count)).map { Int64($0 * multiplier) }
        }
        return Double(text).map { Int64($0) }
    }

    /// "today", "24h", "7d", "2w", "3m", "1y" → the earliest matching date.
    static func since(_ text: String, now: Date, calendar: Calendar) -> Date? {
        if text == "today" { return calendar.startOfDay(for: now) }
        guard let unit = text.last, let amount = Int(text.dropLast()) else { return nil }
        let component: Calendar.Component? = switch unit {
        case "h": .hour
        case "d": .day
        case "w": .weekOfYear
        case "m": .month
        case "y": .year
        default: nil
        }
        return component.flatMap { calendar.date(byAdding: $0, value: -amount, to: now) }
    }
}

public enum Kind: String, CaseIterable, Sendable {
    case folder, image, video, audio, pdf, document, code, app, archive

    init?(name: String) {
        let name = name.lowercased()
        let aliases: [String: Kind] = [
            "dir": .folder, "photo": .image, "picture": .image, "movie": .video, "music": .audio,
            "doc": .document, "zip": .archive, "application": .app,
        ]
        let singular = name.hasSuffix("s") ? String(name.dropLast()) : name
        guard let kind = Kind(rawValue: name) ?? Kind(rawValue: singular) ?? aliases[name] ?? aliases[singular]
        else { return nil }
        self = kind
    }

    /// Spotlight content types (UTIs). A file matches if any of these is in its type tree.
    public var contentTypes: [String] {
        switch self {
        case .folder: ["public.folder"]
        case .image: ["public.image"]
        case .video: ["public.movie"]
        case .audio: ["public.audio"]
        case .pdf: ["com.adobe.pdf"]
        case .document:
            ["public.composite-content", "public.spreadsheet", "public.presentation", "public.rtf",
             "public.plain-text", "org.openxmlformats.wordprocessingml.document", "com.microsoft.word.doc"]
        case .code: ["public.source-code"]
        case .app: ["com.apple.application-bundle"]
        case .archive: ["public.archive"]
        }
    }
}
