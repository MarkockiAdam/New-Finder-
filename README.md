# Seek

A calm, search-first file browser for the Mac.

> Simplicity is the highest form of sophistication.

## Run it

You need macOS 14 or later and Xcode 16 or later.

```bash
swift run Seek
```

Or open `Package.swift` in Xcode and press **⌘R**.

Run the tests:

```bash
swift test
```

Without a Mac, test the search engine on Linux with Docker:

```bash
docker run --rm -v "$PWD":/src -w /src mirror.gcr.io/library/swift:6.1-noble swift test --scratch-path /tmp/build
```

**Tip:** to search and open every folder, give Seek Full Disk Access.
Go to **System Settings → Privacy & Security → Full Disk Access**.

## Make Seek your file browser

Open **Seek → Settings** (**⌘,**):

- **Use Seek as the default file browser.** "Show in Finder" in other apps opens Seek. So does opening a folder.
- **Quit Finder while Seek is open.** Finder closes when Seek opens and comes back when Seek quits.
  Your desktop icons hide while Finder is closed.

Both switch back off in one click.
Finder's Dock icon always stays: macOS doesn't allow removing it without turning off System Integrity Protection.

## Search

Press **⌘F** and type. Seek searches every indexed disk on your Mac with Spotlight.
Pick **This Mac** or the current folder under the search field.

Plain words match file names. Add filters to narrow it down:

| Filter | Finds |
| --- | --- |
| `kind:image` | images. Also `video`, `audio`, `pdf`, `document`, `code`, `app`, `archive`, `folder` |
| `ext:pdf,png` | these file extensions |
| `size:>100mb` | bigger than 100 MB. Use `<` for smaller |
| `modified:7d` | changed in the last 7 days. Also `24h`, `2w`, `3m`, `1y`, `today` |
| `text:invoice` | files with this word inside them |
| `in:~/Documents` | only inside this folder |
| `"tax return"` | quotes keep words together |

Example: `invoice kind:pdf modified:3m`

## Keys

| Key | Action |
| --- | --- |
| **Return** or double-click | Open |
| **Space** | Show or hide the preview |
| **⌘[** and **⌘]** | Back and forward |
| **⌘↑** | Enclosing folder |
| **⌘↓** | Open |
| **⇧⌘G** | Go to folder |
| **⇧⌘N** | New folder |
| **⌘⌫** | Move to Trash |
| **⌥⌘C** | Copy path |
| **⇧⌘.** | Show hidden files |
| **⇧⌘H / ⇧⌘D / ⌥⌘L / ⇧⌘A** | Home, Desktop, Downloads, Applications |

## How it's built

- `Sources/SeekCore`: every decision that doesn't need macOS, fully tested (also on Linux):
  search filters and how they become a Spotlight query, back/forward history, file ordering,
  "Show in Finder" targets, new-folder names, rename rules, the path bar.
- `Sources/Seek`: the SwiftUI app.
  - `Browser`: one window's state and actions.
  - `Spotlight`: live search.
  - The views.
