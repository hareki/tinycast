import AppKit
import SwiftUI

struct ClipboardList: View {

    @Environment(\.metrics) private var metrics
    let results: [ClipboardItem]
    let query: String
    let selectedID: ClipboardItem.ID?
    /// Changes only when the list should scroll, so mouse selection never yanks it.
    let scroll: ScrollIntent
    let onSelect: (ClipboardItem) -> Void
    let onActivate: () -> Void
    let onActions: (ClipboardItem) -> Void
    /// Nil when the entry has nothing left to hand over, which is reported rather than dragged.
    let onDragPayload: (ClipboardItem) -> ClipDragPayload?
    let onDropped: () -> Void
    @Environment(ClipboardStore.self) private var store

    private enum Row: Identifiable {
        case header(String)
        case item(ClipboardItem, slot: Character?)
        var id: String {
            switch self {
            case .header(let title): return "header-" + title
            case .item(let item, _): return item.id.uuidString
            }
        }
    }

    /// Whether the selection sits on flat index 0, whose section header should stay visible.
    private var firstRowSelected: Bool {
        selectedID != nil && selectedID == results.first?.id
    }

    /// Pins share one header; the rest are newest-first, a header per date bucket.
    private var rows: [Row] {
        var rows: [Row] = []
        var currentTitle: String?
        var pinnedSlot = 0
        for item in results {
            let title = item.isPinned ? String(localized: "Pinned") : DateBucket(for: item.createdAt).title
            if title != currentTitle {
                rows.append(.header(title))
                currentTitle = title
            }
            let slot = item.isPinned ? FavoriteSlots.digit(at: pinnedSlot) : nil
            if item.isPinned { pinnedSlot += 1 }
            rows.append(.item(item, slot: slot))
        }
        return rows
    }

    var body: some View {
        let rows = rows
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { row in
                        switch row {
                        case .header(let title):
                            SectionHeader(title: title, isFirst: row.id == rows.first?.id)
                        case .item(let item, let slot):
                            ClipboardRow(
                                item: item, query: query, selected: item.id == selectedID,
                                imageURL: store.imageURL(for: item),
                                ownsImage: store.ownsImage(of: item), slot: slot
                            )
                            .selectionFrame(item.id == selectedID)
                            .contentShape(Rectangle())
                            // The light catcher: `.contextMenu` stalls.
                            .onRightClick { onActions(item) }
                            .onRowClick(
                                select: { onSelect(item) },
                                activate: {
                                    onSelect(item)
                                    onActivate()
                                },
                                drag: RowDrag(
                                    item: { onDragPayload(item)?.dragItem }, dropped: onDropped)
                            )
                        }
                    }
                }
                .padding(.horizontal, metrics.spacing.md)
                .padding(.top, metrics.spacing.xs)
                .hideNativeScrollers()
                .scrollOriginAnchor()
            }
            .edgeDissolve()
            .thinScrollbar()
            // Snap to the origin on the first row so its section header shows too.
            .scrollFollowsSelection(
                scroll, row: selectedID?.uuidString, atOrigin: firstRowSelected, proxy: proxy)
        }
    }
}

enum DateBucket: Int {
    case today, yesterday, thisWeek, thisMonth, earlier

    var title: String {
        switch self {
        case .today: return String(localized: "Today")
        case .yesterday: return String(localized: "Yesterday")
        case .thisWeek: return String(localized: "This Week")
        case .thisMonth: return String(localized: "This Month")
        case .earlier: return String(localized: "Earlier")
        }
    }

    init(for date: Date, now: Date = Date(), calendar: Calendar = .current) {
        if calendar.isDateInToday(date) {
            self = .today
        } else if calendar.isDateInYesterday(date) {
            self = .yesterday
        } else if calendar.isDate(date, equalTo: now, toGranularity: .weekOfYear) {
            self = .thisWeek
        } else if calendar.isDate(date, equalTo: now, toGranularity: .month) {
            self = .thisMonth
        } else {
            self = .earlier
        }
    }
}

private struct ClipboardRow: View {

    @Environment(\.metrics) private var metrics
    let item: ClipboardItem
    let query: String
    let selected: Bool
    let imageURL: URL?
    let ownsImage: Bool
    /// This row's ⌘-digit, or nil when it is not among the first ten visible pins.
    let slot: Character?
    @State private var hovered = false
    @State private var pixelSize: CGSize?

    /// Selection wins over hover when a row is both; otherwise hover shows its fainter layer.
    private var fill: Color {
        if selected { return Theme.Colors.selection }
        if hovered { return Theme.Colors.rowHover }
        return .clear
    }

    var body: some View {
        IconCache.observeStyle()
        return HStack(spacing: metrics.spacing.xl) {
            thumbnail(item.colorValue)
                .frame(width: artworkSize, height: metrics.size.resultRowIcon)
            // No spacing: an empty slot would otherwise cut every title short.
            HStack(spacing: 0) {
                Text(title)
                    .font(metrics.typography.menuRow)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SlotChordReveal(slot: slot)
            }
        }
        .padding(.horizontal, metrics.spacing.md)
        .padding(.vertical, metrics.spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: metrics.radius.row, style: .continuous)
                .fill(fill)
        )
        .armedHover($hovered)
        .task(id: imageURL) {
            guard let imageURL else { return }
            pixelSize = await Task.detached { ImageThumbnail.pixelSize(of: imageURL) }.value
        }
    }

    /// The words searched for are marked, wherever they are.
    private var title: AttributedString {
        var title = AttributedString(previewText)
        for word in query.split(whereSeparator: \.isWhitespace) {
            var start = title.startIndex
            while let match = title[start...].range(of: word, options: .caseInsensitive) {
                title[match].backgroundColor = Theme.Colors.searchHighlight
                start = match.upperBound
            }
        }
        return title
    }

    private var previewText: String {
        switch item.kind {
        // Cap before splitting: never walk a multi-MB clipboard string per row.
        case .text:
            return (item.text ?? "").prefix(200).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        case .image:
            let size = pixelSize.map { " (\(Int($0.width))x\(Int($0.height)))" } ?? ""
            return String(localized: "Image") + size
        case .file:
            return item.filePath.map {
                URL(filePath: $0, directoryHint: .inferFromPath).lastPathComponent
            } ?? String(localized: "File")
        }
    }

    @ViewBuilder
    private func thumbnail(_ color: ColorValue?) -> some View {
        switch item.kind {
        case .text:
            // A colour states itself, so it takes the tile a glyph would otherwise fill.
            if let color {
                ColorSwatch(color: color)
                    .frame(width: artworkSize, height: artworkSize)
            } else {
                symbol(textSymbol)
            }
        case .image:
            AsyncThumbnail(url: imageURL, maxPixel: 64, source: .image(derived: ownsImage)) { image in
                image
                    .resizable()
                    .scaledToFill()
                    .frame(width: artworkSize, height: artworkSize)
                    .clipShape(
                        RoundedRectangle(cornerRadius: metrics.radius.thumbnail, style: .continuous))
            } placeholder: {
                symbol("photo")
            }
        case .file:
            AsyncThumbnail(url: fileURL, maxPixel: 64, source: .file) { image in
                image
                    .resizable()
                    .scaledToFill()
                    .frame(width: artworkSize, height: artworkSize)
                    .clipShape(
                        RoundedRectangle(cornerRadius: metrics.radius.thumbnail, style: .continuous))
            } placeholder: {
                symbol(fileKind.systemImage)
            }
        }
    }

    /// Enlarged by the margin its bitmap carries, so that the tile itself has the artwork's size.
    private func symbol(_ name: String) -> some View {
        let side = artworkSize / IconCache.appIconBody
        return Image(nsImage: IconCache.symbolIcon(named: name)).resizable().frame(width: side, height: side)
    }

    private var textSymbol: String {
        switch item.textForm {
        case .link: "link"
        case .email: "at"
        default: "doc"
        }
    }

    // Not `fileURLWithPath:`, which stats the path: on a network mount that stalls the render.
    private var fileURL: URL? {
        item.filePath.map { URL(filePath: $0, directoryHint: .inferFromPath) }
    }

    private var fileKind: ClipboardFileKind {
        item.filePath.map { ClipboardFileKind.of(path: $0) } ?? .other
    }

    private var artworkSize: CGFloat { metrics.size.headerIconSlot }
}

/// ImageIO for a blob we hold; QuickLook for a referenced file, which may be any type.
enum ThumbnailSource {
    /// `derived` only for a blob we hold, so no copy is ever written beside someone else's file.
    case image(derived: Bool)
    case file
    /// A referenced picture at its own size, or QuickLook's where ImageIO can't read it, as with SVG.
    case picture

    func cached(_ url: URL, maxPixel: CGFloat) -> NSImage? {
        switch self {
        case .image: return ImageThumbnail.cached(url, maxPixel: maxPixel)
        case .file: return FilePreviewThumbnail.cached(url, maxPixel: maxPixel)
        case .picture:
            return ImageThumbnail.cached(url, maxPixel: maxPixel)
                ?? FilePreviewThumbnail.cached(url, maxPixel: maxPixel)
        }
    }

    func loadAsync(_ url: URL, maxPixel: CGFloat) async -> NSImage? {
        switch self {
        case .image(let derived):
            return await ImageThumbnail.loadAsync(
                url, maxPixel: maxPixel, copyingWith: derived ? HelperExecutable.clipboard : nil)
        case .file: return await FilePreviewThumbnail.loadAsync(url, maxPixel: maxPixel)
        case .picture:
            if let image = await ImageThumbnail.loadAsync(url, maxPixel: maxPixel) { return image }
            guard !Task.isCancelled else { return nil }
            return await FilePreviewThumbnail.loadAsync(url, maxPixel: maxPixel)
        }
    }
}

/// A downsampled thumbnail, decoding misses off the main thread.
private struct AsyncThumbnail<Content: View, Placeholder: View>: View {
    let url: URL?
    let maxPixel: CGFloat
    /// Not nested here: the off-main decode would carry this view's isolated `View` conformances.
    var source: ThumbnailSource = .image(derived: false)
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                content(Image(nsImage: image))
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            guard let url else {
                image = nil
                return
            }
            if let hit = source.cached(url, maxPixel: maxPixel) {
                image = hit
                return
            }
            image = nil  // show the placeholder while a new image decodes
            let loaded = await source.loadAsync(url, maxPixel: maxPixel)
            guard !Task.isCancelled else { return }
            image = loaded
        }
    }
}

struct ClipboardPreview: View {

    let item: ClipboardItem?
    @Environment(ClipboardStore.self) private var store

    var body: some View {
        if let item {
            DetailsPane(id: item.id) {
                content(for: item)
            } facts: {
                ClipboardInfoSection(item: item, imageURL: store.imageURL(for: item))
            }
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private func content(for item: ClipboardItem) -> some View {
        switch item.kind {
        case .text:
            if let color = item.colorValue {
                ColorPreview(color: color, text: item.text ?? "")
            } else {
                DetailsText(text: item.text ?? "").id(item.id)
            }
        case .image:
            ImagePreviewStage(
                url: store.imageURL(for: item), source: .image(derived: store.ownsImage(of: item)))
        case .file:
            if let path = item.filePath { FilePreviewStage(path: path) }
        }
    }
}

/// A picture at its own size, or scaled down to fit, but never enlarged.
struct ImagePreviewStage: View {
    @Environment(\.metrics) private var metrics
    let url: URL?
    let source: ThumbnailSource

    var body: some View {
        AsyncThumbnail(url: url, maxPixel: metrics.size.clipboardPreviewPixel, source: source) { image in
            ViewThatFits {
                image
                image.resizable().scaledToFit()
            }
            .clipShape(RoundedRectangle(cornerRadius: metrics.radius.formField, style: .continuous))
        } placeholder: {
            Color.clear
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, metrics.spacing.xs)
        .padding(.horizontal, metrics.scaled(16))
    }
}

/// The "Information" block; disk-touching details are gathered off the main actor.
private struct ClipboardInfoSection: View {
    let item: ClipboardItem
    let imageURL: URL?

    @State private var details = Details()

    private struct Details: Equatable, Sendable {
        var characters: Int?
        var words: Int?
        var pixelSize: CGSize?
        var fileBytes: Int?
        var typeName: String?
    }

    /// Relative day plus exact time; shared, `DateFormatter` being expensive to build.
    @MainActor private static let copiedFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    var body: some View {
        InfoSection(rows: rows)
            .task(id: item.id) { await loadDetails() }
    }

    /// Empty until it is known, so that no row below it moves.
    private var sizeRow: InfoRow {
        InfoRow(
            label: String(localized: "Size"),
            value: details.fileBytes.map { Int64($0).formatted(.byteCount(style: .file)) } ?? "")
    }

    private var rows: [InfoRow] {
        var rows: [InfoRow] = []
        if let source {
            rows.append(InfoRow(label: String(localized: "Source"), value: source.name, icon: source.icon))
        }
        switch item.kind {
        case .text:
            let isColor = item.colorValue != nil
            rows.append(
                InfoRow(
                    label: String(localized: "Type"),
                    value: isColor ? String(localized: "Color") : String(localized: "Text")))
            // A colour's own notations are the pane above; its length is not what you came for.
            if !isColor {
                rows.append(
                    InfoRow(
                        label: String(localized: "Characters"),
                        value: details.characters?.formatted() ?? ""))
                rows.append(
                    InfoRow(label: String(localized: "Words"), value: details.words?.formatted() ?? ""))
            }
        case .image:
            rows.append(InfoRow(label: String(localized: "Type"), value: String(localized: "Image")))
            rows.append(
                InfoRow(
                    label: String(localized: "Dimensions"),
                    value: details.pixelSize.map { "\(Int($0.width))×\(Int($0.height))" } ?? ""))
            rows.append(sizeRow)
        case .file:
            let path = item.filePath ?? ""
            rows.append(
                InfoRow(
                    label: String(localized: "Type"),
                    value: details.typeName ?? ClipboardFileKind.of(path: path).title))
            rows.append(
                InfoRow(
                    label: String(localized: "Path"),
                    value: (path as NSString).abbreviatingWithTildeInPath))
            rows.append(sizeRow)
        }
        rows.append(
            InfoRow(
                label: String(localized: "Copied"),
                value: Self.copiedFormatter.string(from: item.createdAt)))
        return rows
    }

    private var source: (name: String, icon: NSImage)? {
        IconCache.observeStyle()
        guard let bundleID = item.sourceBundleID,
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        else { return nil }
        return (url.deletingPathExtension().lastPathComponent, IconCache.icon(forFile: url.path))
    }

    private func loadDetails() async {
        // Only a text entry: a file's `text` is its path, and counting its words says nothing.
        let text = item.kind == .text ? item.text : nil
        let url = imageURL
        let filePath = item.filePath
        details = await Task.detached(priority: .userInitiated) {
            var details = Details()
            if let text {
                details.characters = text.count
                details.words = Self.wordCount(text)
            }
            if let url {
                details.pixelSize = ImageThumbnail.pixelSize(of: url)
                details.fileBytes = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
            }
            if let filePath {
                let fileURL = URL(fileURLWithPath: filePath)
                let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
                details.fileBytes = values?.fileSize
                details.typeName = values?.contentType?.localizedDescription
            }
            return details
        }.value
    }

    /// Single pass: `split(whereSeparator:)` allocates per word, which a multi-MB copy feels.
    private nonisolated static func wordCount(_ text: String) -> Int {
        var count = 0
        var inWord = false
        for scalar in text.unicodeScalars {
            let separator = CharacterSet.whitespacesAndNewlines.contains(scalar)
            if !separator && !inWord { count += 1 }
            inWord = !separator
        }
        return count
    }
}
