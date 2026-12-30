import SwiftUI

extension Theme {
    /// Lets a rule fade out before it reaches its ends, as Raycast's do.
    static func fadingEnds(
        _ share: CGFloat = 0.1, from start: UnitPoint = .leading, to end: UnitPoint = .trailing
    ) -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0), .init(color: .black, location: share),
                .init(color: .black, location: 1 - share), .init(color: .clear, location: 1)
            ], startPoint: start, endPoint: end)
    }
}

extension Text {
    /// Text's own version ignores the palette's levels and takes half of its white instead.
    func foregroundStyle(_ level: HierarchicalShapeStyle) -> some View {
        modifier(TextLevel(level: level))
    }
}

private struct TextLevel: ViewModifier {
    let level: HierarchicalShapeStyle

    func body(content: Content) -> some View { content.foregroundStyle(level) }
}

/// What text and symbols inherit on the palette, its menus and its dialogs.
struct PaletteText: ViewModifier {
    @Environment(\.metrics) private var metrics

    func body(content: Content) -> some View {
        content
            .font(metrics.typography.rowTitle)
            .tracking(0.1 * metrics.scale)
            // The system's own levels are dimmer: 85, 55 and 25 percent.
            .foregroundStyle(
                Theme.Colors.textPrimary, Theme.Colors.textSecondary, Theme.Colors.textTertiary
            )
            // Three levels would otherwise spread over the layers of a symbol.
            .symbolRenderingMode(.monochrome)
    }
}

/// The rule between a list and its preview, which fades out before it reaches the window's edge.
struct PaneDivider: View {
    @Environment(\.metrics) private var metrics

    var body: some View {
        Rectangle()
            .fill(Theme.Colors.separator)
            .frame(width: Theme.Size.hairline)
            .mask(Theme.fadingEnds(0.08, from: .top, to: .bottom))
            .padding(.top, metrics.spacing.xs)
            .ignoresSafeArea(edges: .bottom)
    }
}

/// A preview of one fixed height, over facts that scroll away under the footer.
struct DetailsPane<ID: Hashable, Preview: View, Facts: View>: View {
    @Environment(\.metrics) private var metrics
    /// Scrolls the facts back to their top when it changes.
    let id: ID
    @ViewBuilder let preview: Preview
    @ViewBuilder let facts: Facts

    var body: some View {
        VStack(spacing: 0) {
            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(height: metrics.scaled(216) + metrics.spacing.xs)
            ScrollView {
                facts
                    .padding([.top, .horizontal], metrics.scaled(16))
                    .hideNativeScrollers()
            }
            .detailsFade(.facts)
            .id(id)
        }
    }
}

/// Text shown exactly as it was stored.
struct DetailsText: View {
    @Environment(\.metrics) private var metrics
    let text: String

    var body: some View {
        ScrollView {
            Text(text)
                .font(Font(metrics.typography.textNSFont(.subheadline, monospaced: true)))
                .tracking(0)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.horizontal, metrics.scaled(24))
                .padding(.top, metrics.spacing.xs + metrics.scaled(16))
                .padding(.bottom, metrics.scaled(16))
                .hideNativeScrollers()
        }
        .detailsFade(.preview)
        .thinScrollbar()
    }
}

/// Dims an edge by how much it hides, and at an edge no bar covers, not at all once it hides nothing.
private struct DetailsFade: ViewModifier {
    enum Part {
        case preview
        case facts
    }

    private struct Hidden: Equatable {
        var above: CGFloat = 0
        var below: CGFloat = 0
    }

    @Environment(\.metrics) private var metrics
    let part: Part
    @State private var hidden = Hidden()

    /// How much an edge hides once its fade is at full strength; past that, scrolling redraws nothing.
    private var top: CGFloat { metrics.scaled(part == .preview ? 96 : 32) }
    private var bottom: CGFloat { metrics.scaled(72) }

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Hidden.self) { [top, bottom] geo in
                let above = geo.contentOffset.y + geo.contentInsets.top
                let below =
                    geo.contentSize.height + geo.contentInsets.bottom - geo.containerSize.height
                    - geo.contentOffset.y
                return Hidden(above: min(max(0, above), top), below: min(max(0, below), bottom))
            } action: { _, new in
                hidden = new
            }
            .mask(
                GeometryReader { geo in
                    LinearGradient(
                        stops: stops(height: geo.size.height), startPoint: .top, endPoint: .bottom)
                }
                .ignoresSafeArea()
            )
    }

    private func stops(height: CGFloat) -> [Gradient.Stop] {
        guard height > 0, hidden != Hidden() else { return [.init(color: .black, location: 0)] }
        let above = hidden.above / top
        let below = hidden.below / bottom
        let topMiddle = top / 2 * (part == .preview ? 1 : above)
        let bottomMiddle = bottom / 2 * (part == .facts ? 1 : below)
        return [
            .init(color: .clear, location: 0),
            .init(color: .black.opacity(1 - 0.85 * above), location: topMiddle / height),
            .init(color: .black, location: top / height),
            .init(color: .black, location: 1 - bottom / height),
            .init(color: .black.opacity(1 - 0.75 * below), location: 1 - bottomMiddle / height),
            .init(color: .clear, location: 1)
        ]
    }
}

extension View {
    fileprivate func detailsFade(_ part: DetailsFade.Part) -> some View {
        modifier(DetailsFade(part: part))
    }
}

/// One line of a preview's "Information" block.
struct InfoRow: Identifiable {
    let label: String
    let value: String
    var icon: NSImage?
    var id: String { label }
}

/// A preview's "Information" block; every other line is striped, with no rules.
struct InfoSection: View {
    @Environment(\.metrics) private var metrics
    let rows: [InfoRow]

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.sm) {
            Text("Information")
                .font(metrics.typography.sectionHeader)
                .foregroundStyle(.secondary)
                .padding(.horizontal, metrics.spacing.md)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    line(row, isStriped: index.isMultiple(of: 2))
                }
            }
        }
    }

    private func line(_ row: InfoRow, isStriped: Bool) -> some View {
        HStack(spacing: metrics.spacing.sm) {
            Text(row.label).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let icon = row.icon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 16 / IconCache.appIconExtent, height: 16 / IconCache.appIconExtent)
                    .frame(width: 16, height: 16)
            }
            Text(row.value).lineLimit(1).truncationMode(.middle)
        }
        .font(metrics.typography.sectionHeader)
        .padding(.horizontal, metrics.spacing.md)
        .frame(height: metrics.scaled(28))
        .background(
            Theme.Colors.textPrimary.opacity(isStriped ? 0.02 : 0),
            in: RoundedRectangle(cornerRadius: metrics.radius.menu, style: .continuous))
    }
}
