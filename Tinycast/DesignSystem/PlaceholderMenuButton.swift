import SwiftUI

/// The one button of a text area's toolbar, which opens its placeholder menu.
struct PlaceholderMenuButton: View {
    let isOpen: Bool
    @Binding var frame: CGRect
    let action: () -> Void

    @Environment(\.metrics) private var metrics
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            SymbolImage(name: "character.textbox", size: metrics.scaled(14))
                .foregroundStyle(Theme.Colors.textTertiary)
                .frame(width: metrics.scaled(32), height: metrics.scaled(32))
                .background(
                    hovered || isOpen ? Theme.Colors.rowHover : .clear,
                    in: RoundedRectangle(cornerRadius: metrics.radius.barControl, style: .continuous)
                )
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help("Insert Placeholder")
        .accessibilityLabel("Insert Placeholder")
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            frame = $0
        }
    }
}
