import SwiftUI

struct FormRow<Content: View>: View {
    let title: String
    let alignment: VerticalAlignment
    let labelInset: CGFloat?
    let content: Content

    @Environment(\.metrics) private var metrics

    /// No title lines a row up under the labelled ones above it.
    init(
        _ title: LocalizedStringResource? = nil, alignment: VerticalAlignment = .center,
        labelInset: CGFloat? = nil, @ViewBuilder content: () -> Content
    ) {
        self.init(
            verbatim: title?.resolved() ?? "", alignment: alignment, labelInset: labelInset, content: content)
    }

    /// For a title Tinycast didn't write.
    init(
        verbatim title: String, alignment: VerticalAlignment = .center, labelInset: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.alignment = alignment
        self.labelInset = labelInset
        self.content = content()
    }

    var body: some View {
        HStack(alignment: alignment, spacing: metrics.scaled(24)) {
            Text(title)
                .font(metrics.typography.sectionHeader)
                .foregroundStyle(Theme.Colors.textSecondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, labelInset ?? (alignment == .top ? metrics.spacing.lg : 0))
            content.frame(width: metrics.scaled(360), alignment: .leading)
            Color.clear.frame(maxWidth: .infinity).frame(height: 0)
        }
    }
}
