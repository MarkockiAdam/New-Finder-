import Foundation
import Testing
@testable import SeekCore

struct SearchQueryTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    @Test("plain words are name terms") func plainWords() {
        #expect(SearchQuery("tax 2026").terms == ["tax", "2026"])
    }

    @Test("quotes keep spaces together") func quotes() {
        let query = SearchQuery(#""tax return" in:"~/My Files""#)
        #expect(query.terms == ["tax return"])
        #expect(query.folder?.hasSuffix("/My Files") == true)
        #expect(query.folder?.hasPrefix("~") == false)
    }

    @Test("filters combine") func filtersCombine() {
        let query = SearchQuery("invoice kind:pdfs ext:.PDF,png size:>1.5mb text:acme", now: now)
        #expect(query.terms == ["invoice"])
        #expect(query.kinds == [.pdf])
        #expect(query.extensions == ["pdf", "png"])
        #expect(query.minSize == 1_500_000)
        #expect(query.contentTerms == ["acme"])
    }

    @Test(arguments: [("<2gb", nil, 2_000_000_000), (">=10kb", 10_000, nil), ("500", 500, nil)] as [(String, Int64?, Int64?)])
    func size(text: String, min: Int64?, max: Int64?) {
        let query = SearchQuery("size:\(text)")
        #expect(query.minSize == min)
        #expect(query.maxSize == max)
    }

    @Test("modified windows") func modified() {
        #expect(SearchQuery("modified:7d", now: now, calendar: calendar).modifiedSince == now.addingTimeInterval(-7 * 86_400))
        #expect(SearchQuery("modified:24h", now: now, calendar: calendar).modifiedSince == now.addingTimeInterval(-86_400))
        #expect(SearchQuery("modified:today", now: now, calendar: calendar).modifiedSince == calendar.startOfDay(for: now))
        #expect(SearchQuery("modified:soon", now: now, calendar: calendar).modifiedSince == nil)
    }

    @Test("kind aliases") func kindAliases() {
        #expect(SearchQuery("kind:photos kind:docs kind:dir kind:Music").kinds == [.image, .document, .folder, .audio])
    }

    @Test("unknown keys and kinds stay searchable") func unknownKeys() {
        #expect(SearchQuery("re:meeting").terms == ["re:meeting"])
        #expect(SearchQuery("kind:spaceship").terms == ["spaceship"])
    }

    @Test("half typed filters and in alone are not a search") func notASearch() {
        #expect(!SearchQuery("kind:").hasCriteria)
        #expect(!SearchQuery("in:~/Downloads").hasCriteria)
        #expect(!SearchQuery("   ").hasCriteria)
        #expect(SearchQuery("in:~/Downloads kind:image").hasCriteria)
    }
}
