import SwiftUI

/// The one place a colour is drawn, over the checkerboard that makes its alpha visible.
struct ColorSwatch: View {
    @Environment(\.metrics) private var metrics
    let color: ColorValue
    var cornerRadius: CGFloat?
    var border = Theme.Colors.cardStroke

    /// A colour is content, not chrome, so it carries the same hairline a thumbnail does.
    var body: some View {
        let shape = RoundedRectangle(
            cornerRadius: cornerRadius ?? metrics.radius.thumbnail, style: .continuous)
        shape
            .fill(Theme.Colors.controlSurface)
            // Built only where there is alpha, else every row pays for a Canvas nothing can see.
            .overlay { if color.hasAlpha { CheckerboardPattern(cell: metrics.spacing.md).clipShape(shape) } }
            .overlay { shape.fill(color.swiftUIColor) }
            .overlay { shape.strokeBorder(border, lineWidth: 0.5) }
            // A swatch renders no text at all, so VoiceOver would otherwise reach nothing.
            .accessibilityElement()
            .accessibilityLabel(ColorFormat.primary(for: color).string(for: color))
    }
}

/// The transparency backdrop: two greys, so a half-alpha colour reads as translucent.
private struct CheckerboardPattern: View {
    let cell: CGFloat

    var body: some View {
        Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)), with: .color(Theme.Colors.checkerLight))
            let columns = Int((size.width / cell).rounded(.up))
            let rows = Int((size.height / cell).rounded(.up))
            for row in 0..<rows {
                for column in 0..<columns where (row + column).isMultiple(of: 2) {
                    context.fill(
                        Path(
                            CGRect(
                                x: CGFloat(column) * cell, y: CGFloat(row) * cell,
                                width: cell, height: cell)),
                        with: .color(Theme.Colors.checkerDark))
                }
            }
        }
        .drawingGroup()
    }
}

extension ColorValue {
    var swiftUIColor: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
