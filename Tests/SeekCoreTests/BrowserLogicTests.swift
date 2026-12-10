import Foundation
import Testing
@testable import SeekCore

struct HistoryTests {
    @Test("back and forward walk the trail like a web browser") func trail() {
        var history = History<String>()
        #expect(!history.canGoBack && !history.canGoForward)
        history.leave("/a")              // a → b
        history.leave("/b")              // b → c
        #expect(history.goBack(from: "/c") == "/b")
        #expect(history.goBack(from: "/b") == "/a")
        #expect(history.goBack(from: "/a") == nil)
        #expect(history.goForward(from: "/a") == "/b")
        #expect(history.goForward(from: "/b") == "/c")
        #expect(history.goForward(from: "/c") == nil)
    }

    @Test("going somewhere new forgets forward") func newPlaceClearsForward() {
        var history = History<String>()
        history.leave("/a")
        _ = history.goBack(from: "/b")
        #expect(history.canGoForward)
        history.leave("/a")
        #expect(!history.canGoForward)
        #expect(history.back == ["/a"])
    }
}

struct PathsTests {
    @Test("parent stops at the root") func parent() {
        #expect(Paths.parent(of: "/Users/me") == "/Users")
        #expect(Paths.parent(of: "/Users") == "/")
        #expect(Paths.parent(of: "/") == "/")
    }

    @Test("ancestors run from the root down") func ancestors() {
        #expect(Paths.ancestors(of: "/Users/me/Documents") == ["/", "/Users", "/Users/me", "/Users/me/Documents"])
        #expect(Paths.ancestors(of: "/") == ["/"])
    }

    @Test("only a leading home folder becomes ~") func home() {
        #expect(Paths.abbreviatingHome("/Users/me", home: "/Users/me") == "~")
        #expect(Paths.abbreviatingHome("/Users/me/Projects", home: "/Users/me") == "~/Projects")
        #expect(Paths.abbreviatingHome("/Users/meg/Projects", home: "/Users/me") == "/Users/meg/Projects")
        #expect(Paths.abbreviatingHome("/Volumes/Backup/Users/me/x", home: "/Users/me") == "/Volumes/Backup/Users/me/x")
    }

    @Test("show in finder: a lone folder opens, files get selected in their folder") func reveal() {
        let folders: Set = ["/Users/me/Projects"]
        let isFolder = { folders.contains($0) }
        let lone = Paths.revealTarget(for: ["/Users/me/Projects"], isFolder: isFolder)
        #expect(lone?.folder == "/Users/me/Projects")
        #expect(lone?.selection == [])

        let file = Paths.revealTarget(for: ["/Users/me/Projects/a.swift"], isFolder: isFolder)
        #expect(file?.folder == "/Users/me/Projects")
        #expect(file?.selection == ["/Users/me/Projects/a.swift"])

        let several = Paths.revealTarget(for: ["/Users/me/Projects", "/Users/me/notes.txt"], isFolder: isFolder)
        #expect(several?.folder == "/Users/me")
        #expect(several?.selection == ["/Users/me/Projects", "/Users/me/notes.txt"])

        #expect(Paths.revealTarget(for: [], isFolder: isFolder) == nil)
    }

    @Test("new folders count up past taken names") func untitled() {
        #expect(Paths.untitledFolderName { _ in false } == "untitled folder")
        let taken: Set = ["untitled folder", "untitled folder 2"]
        #expect(Paths.untitledFolderName { taken.contains($0) } == "untitled folder 3")
    }

    @Test(arguments: ["a/b", "a:b", ".", "..", String(repeating: "é", count: 200)])
    func badNames(name: String) {
        #expect(Paths.renameProblem(name) != nil)
    }

    @Test(arguments: ["Tax 2026", ".hidden", "émojis 🎉", "a.b.c"])
    func goodNames(name: String) {
        #expect(Paths.renameProblem(name) == nil)
    }

    @Test("system volumes are hidden from the sidebar") func volumes() {
        #expect(Paths.isUserVolume("/"))
        #expect(Paths.isUserVolume("/Volumes/USB"))
        #expect(!Paths.isUserVolume("/System/Volumes/Preboot/Cryptexes/OS"))
    }
}

struct FileItemTests {
    func item(_ name: String, folder: Bool = false, size: Int64 = 1) -> FileItem {
        FileItem(url: URL(filePath: "/x/\(name)"), name: name, isFolder: folder, size: folder ? -1 : size,
                 modified: .distantPast, kind: "")
    }

    @Test("folders come first, then the chosen order") func arrange() {
        let items = [item("b.txt", size: 5), item("Zed", folder: true), item("a.txt", size: 9), item("Alpha", folder: true)]
        let byName = FileItem.arrange(items, by: [KeyPathComparator(\FileItem.name)])
        #expect(byName.map(\.name) == ["Alpha", "Zed", "a.txt", "b.txt"])
        let bySizeDown = FileItem.arrange(items, by: [KeyPathComparator(\FileItem.size, order: .reverse)])
        #expect(bySizeDown.map(\.name) == ["Zed", "Alpha", "a.txt", "b.txt"])
    }

    @Test("no order keeps Spotlight's ranking, still folders first") func keepsRanking() {
        let items = [item("c"), item("F", folder: true), item("a")]
        #expect(FileItem.arrange(items, by: []).map(\.name) == ["F", "c", "a"])
    }

    @Test("folders show a dash for size") func size() {
        #expect(item("F", folder: true).sizeText == "—")
        #expect(item("f").sizeText != "—")
        #expect(item("f").id == "/x/f")
        #expect(item("f").parentPath == "/x")
    }
}

struct SpotlightConditionTests {
    @Test("every filter becomes its own group, and no group is empty") func groups() {
        let since = Date(timeIntervalSince1970: 0)
        var query = SearchQuery("tax kind:image ext:pdf,png size:>1mb size:<2gb text:acme")
        query.modifiedSince = since
        let groups = query.spotlightConditions
        #expect(!groups.contains { $0.isEmpty })
        #expect(groups == [
            [SpotlightCondition("kMDItemFSName", .like, .text("*tax*"))],
            [SpotlightCondition("kMDItemTextContent", .contains, .text("acme"))],
            [SpotlightCondition("kMDItemContentTypeTree", .equals, .text("public.image"))],
            [SpotlightCondition("kMDItemFSName", .likeCaseInsensitive, .text("*.pdf")),
             SpotlightCondition("kMDItemFSName", .likeCaseInsensitive, .text("*.png"))],
            [SpotlightCondition("kMDItemFSSize", .atLeast, .number(1_000_000))],
            [SpotlightCondition("kMDItemFSSize", .atMost, .number(2_000_000_000))],
            [SpotlightCondition("kMDItemFSContentChangeDate", .atLeast, .date(since))],
        ])
    }

    @Test("a single filter is a single one-condition group (the case that crashed Spotlight)") func single() {
        #expect(SearchQuery("kind:image").spotlightConditions.map(\.count) == [1])
    }

    @Test("no criteria, no conditions") func empty() {
        #expect(SearchQuery("in:~/Documents").spotlightConditions.isEmpty)
    }
}
