import Foundation

/// Path rules the browser follows, kept free of AppKit so they can be tested anywhere.
public enum Paths {
    /// "/Users/me" → "/Users". The root stays the root.
    public static func parent(of path: String) -> String {
        path == "/" ? "/" : NSString(string: path).deletingLastPathComponent
    }

    /// "/Users/me/Documents" → ["/", "/Users", "/Users/me", "/Users/me/Documents"], for the path bar.
    public static func ancestors(of path: String) -> [String] {
        var result = [path]
        while let first = result.first {
            let up = parent(of: first)
            guard up != first, !up.isEmpty else { break }
            result.insert(up, at: 0)
        }
        return result
    }

    /// "/Users/me/Projects" → "~/Projects". Only a leading home folder is shortened.
    public static func abbreviatingHome(_ path: String, home: String) -> String {
        if path == home { return "~" }
        return path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    /// Where "Show in Finder" lands: a lone folder opens; otherwise the first item's folder opens
    /// with the items selected.
    public static func revealTarget(
        for paths: [String], isFolder: (String) -> Bool
    ) -> (folder: String, selection: Set<String>)? {
        guard let first = paths.first else { return nil }
        if paths.count == 1, isFolder(first) { return (first, []) }
        return (parent(of: first), Set(paths))
    }

    /// "untitled folder", then "untitled folder 2", "untitled folder 3"…, like Finder.
    public static func untitledFolderName(isTaken: (String) -> Bool) -> String {
        var name = "untitled folder"
        var number = 2
        while isTaken(name) {
            name = "untitled folder \(number)"
            number += 1
        }
        return name
    }

    /// Why a (trimmed, non-empty) name can't be used, or nil when it's fine.
    public static func renameProblem(_ name: String) -> String? {
        if name.contains("/") || name.contains(":") { return "A name can’t contain “/” or “:”." }
        if name == "." || name == ".." { return "“\(name)” is reserved by macOS." }
        if name.utf8.count > 255 { return "That name is too long." }
        return nil
    }

    /// macOS mounts its own internals (Cryptexes, Preboot) under /System/Volumes; they aren't the user's disks.
    public static func isUserVolume(_ path: String) -> Bool {
        !path.hasPrefix("/System/Volumes/")
    }
}
