import QuickLookUI
import SeekCore
import SwiftUI

struct PreviewPane: View {
    let item: FileItem?

    var body: some View {
        if let item {
            VStack(alignment: .leading, spacing: 14) {
                QuickLook(url: item.url)
                    .frame(maxWidth: .infinity, minHeight: 220, maxHeight: 360)
                    .clipShape(.rect(cornerRadius: 10))

                Text(item.name)
                    .font(.title3.weight(.semibold))
                    .lineLimit(3)
                    .textSelection(.enabled)

                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
                    row("Kind", item.kind)
                    if item.size >= 0 { row("Size", item.sizeText) }
                    row("Modified", item.modified.formatted(date: .abbreviated, time: .shortened))
                    row("Where", item.parentPath)
                }
                .font(.callout)

                Spacer(minLength: 0)
            }
            .padding(16)
        } else {
            ContentUnavailableView("No Selection", systemImage: "eye", description: Text("Select a file to preview it."))
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled)
        }
    }
}

/// The system Quick Look view, so every file type macOS can preview just works.
private struct QuickLook: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> QLPreviewView {
        let view = QLPreviewView(frame: .zero, style: .normal)!
        view.autostarts = true
        return view
    }

    func updateNSView(_ view: QLPreviewView, context: Context) {
        if view.previewItem?.previewItemURL != url {
            view.previewItem = url as NSURL
        }
    }
}
