import SwiftUI

/// Fill and hover for every lead card, so none can answer a selection differently from another.
private struct LeadCardChrome: ViewModifier {
    @Environment(\.metrics) private var metrics
    let selected: Bool
    @State private var hovered = false

    func body(content: Content) -> some View {
        content
            .background(shape.fill(fill))
            .armedHover($hovered)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: metrics.radius.card, style: .continuous)
    }

    private var fill: Color {
        if selected { return Theme.Colors.selection }
        if hovered { return Theme.Colors.rowHover }
        return Theme.Colors.selection.opacity(0.3)
    }
}

extension View {
    /// Padding stays each card's own: a meeting card is deliberately shorter than an answer.
    func leadCard(selected: Bool) -> some View {
        modifier(LeadCardChrome(selected: selected))
    }
}

struct LeadCardColumn: View {
    @Environment(\.metrics) private var metrics
    let text: AttributedString
    let badge: String?
    var weight: Font.Weight = .semibold

    var body: some View {
        VStack(spacing: metrics.spacing.md) {
            Text(text)
                .font(.system(size: metrics.scaled(24), weight: weight))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let badge { LeadCardBadge(text: badge) }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, metrics.spacing.md)
    }
}

private struct LeadCardBadge: View {
    @Environment(\.metrics) private var metrics
    let text: String

    var body: some View {
        Text(text)
            .font(metrics.typography.sectionHeader)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, metrics.spacing.md)
            .frame(height: metrics.scaled(20))
            .background(
                RoundedRectangle(cornerRadius: metrics.radius.keyCap, style: .continuous)
                    .fill(Theme.Colors.controlSurface)
            )
    }
}
