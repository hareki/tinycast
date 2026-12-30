import SwiftUI

struct ModalActionButtonStyle: ButtonStyle {
    enum Role { case standard, primary, cancel, destructive }

    let role: Role
    var fillsWidth = true

    func makeBody(configuration: Configuration) -> some View {
        ButtonBody(configuration: configuration, role: role, fillsWidth: fillsWidth)
    }

    private struct ButtonBody: View {
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.metrics) private var metrics
        let configuration: ButtonStyleConfiguration
        let role: Role
        let fillsWidth: Bool

        var body: some View {
            configuration.label
                .font(metrics.typography.rowTrailing)
                .foregroundStyle(labelColor)
                .padding(.horizontal, metrics.scaled(16))
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .frame(height: metrics.size.dialogButtonHeight)
                .contentShape(Capsule())
                .background(Capsule().fill(fill))
                .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
                .animation(
                    configuration.isPressed ? nil : .easeOut(duration: Theme.Duration.dialogEnter),
                    value: configuration.isPressed)
        }

        private var fill: Color {
            switch role {
            case .primary:
                Theme.Colors.primaryAction.opacity(0.2)
            case .destructive:
                Theme.Colors.destructive.opacity(0.2)
            case .standard, .cancel:
                Theme.Colors.controlSurface
            }
        }

        private var labelColor: Color {
            switch role {
            case .standard: Theme.Colors.textPrimary
            case .primary: Theme.Colors.primaryAction
            case .cancel: Theme.Colors.textSecondary
            case .destructive: Theme.Colors.destructive
            }
        }
    }
}

extension ButtonStyle where Self == ModalActionButtonStyle {
    static func modalAction(
        _ role: ModalActionButtonStyle.Role, fillsWidth: Bool = true
    ) -> ModalActionButtonStyle {
        ModalActionButtonStyle(role: role, fillsWidth: fillsWidth)
    }
}
