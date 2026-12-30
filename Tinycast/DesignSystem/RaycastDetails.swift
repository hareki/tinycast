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
