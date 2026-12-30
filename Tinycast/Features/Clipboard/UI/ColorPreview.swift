import SwiftUI

/// A colour entry's preview: the colour and the copied text, the notations being ⌘K's business.
struct ColorPreview: View {
    @Environment(\.metrics) private var metrics
    let color: ColorValue
    let text: String

    /// A white paint card in either appearance, with the colour's name on its foot.
    var body: some View {
        VStack(spacing: 0) {
            ColorSwatch(
                color: color, cornerRadius: metrics.radius.barControl,
                border: isPale ? .black.opacity(0.2) : .clear
            )
            .frame(height: metrics.scaled(120))
            Text(text)
                .font(metrics.typography.sectionHeader)
                .foregroundStyle(.black)
                .textSelection(.enabled)
                .lineLimit(1)
                .padding(.horizontal, metrics.spacing.xs)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: metrics.scaled(40))
        }
        .padding(metrics.spacing.xs)
        .frame(width: metrics.scaled(188))
        .background(.white, in: RoundedRectangle(cornerRadius: metrics.radius.formField, style: .continuous))
        .padding(.top, metrics.spacing.xs)
    }

    /// Too close to the card's own white to show where it ends.
    private var isPale: Bool {
        let luminance =
            0.2126 * pow(color.red, 2.2) + 0.7152 * pow(color.green, 2.2) + 0.0722 * pow(color.blue, 2.2)
        return luminance * color.alpha + 1 - color.alpha > 0.475
    }
}
