import SwiftUI

struct FormFieldChrome: ViewModifier {
    let focused: Bool
    @Environment(\.metrics) private var metrics
    @Environment(\.isInvalidField) private var isInvalid

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: metrics.radius.formField, style: .continuous)
        content
            .background(Theme.Colors.cardFill, in: shape)
            .formRing(cornerRadius: metrics.radius.formField, focused: focused, isInvalid: isInvalid)
    }
}

extension View {
    func formFieldChrome(focused: Bool) -> some View {
        modifier(FormFieldChrome(focused: focused))
    }
}
