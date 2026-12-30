import SwiftUI

extension View {
    func dialogTextField(focused: Bool) -> some View {
        modifier(DialogTextField(focused: focused))
    }
}

private struct DialogTextField: ViewModifier {
    let focused: Bool
    @Environment(\.metrics) private var metrics

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .labelsHidden()
            .font(metrics.typography.rowTitle)
            .padding(.horizontal, metrics.spacing.xl)
            .frame(height: metrics.size.dialogButtonHeight)
            .formFieldChrome(focused: focused)
    }
}
