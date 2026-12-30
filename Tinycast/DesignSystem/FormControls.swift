import SwiftUI

/// Raycast's checkbox: an outline that never fills, beside a label in small type.
struct FormCheckboxStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Checkbox(configuration: configuration)
    }

    private struct Checkbox: View {
        private static let cornerRadius: CGFloat = 4

        @Environment(\.metrics) private var metrics
        @Environment(\.isFocused) private var isFocused
        @Environment(\.labelsVisibility) private var labelsVisibility
        let configuration: ToggleStyleConfiguration

        var body: some View {
            HStack(alignment: .top, spacing: metrics.spacing.md) {
                Polyline(
                    side: 14, points: [CGPoint(x: 4, y: 6.5), CGPoint(x: 6.5, y: 9), CGPoint(x: 10, y: 4)]
                )
                .stroke(
                    Theme.Colors.textPrimary.opacity(configuration.isOn ? 0.8 : 0),
                    style: StrokeStyle(
                        lineWidth: metrics.scaled(18) / 10, lineCap: .round, lineJoin: .round)
                )
                .frame(width: metrics.scaled(14), height: metrics.scaled(14))
                .formRing(cornerRadius: Self.cornerRadius, focused: isFocused)
                if labelsVisibility != .hidden {
                    configuration.label
                        .font(metrics.typography.sectionHeader)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .contentShape(.rect)
            .onTapGesture { configuration.isOn.toggle() }
            .accessibilityRepresentation {
                Toggle(isOn: configuration.$isOn) { configuration.label }
            }
        }
    }
}

extension ToggleStyle where Self == FormCheckboxStyle {
    static var formCheckbox: FormCheckboxStyle { FormCheckboxStyle() }
}

/// The mark of a field that opens a menu, smaller than any chevron SF Symbols has.
struct FormChevron: View {
    @Environment(\.metrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isOpen: Bool

    var body: some View {
        Polyline(
            side: 16, points: [CGPoint(x: 5.75, y: 6.75), CGPoint(x: 8, y: 9.25), CGPoint(x: 10.25, y: 6.75)]
        )
        .stroke(
            isOpen ? Theme.Colors.textPrimary : Theme.Colors.textSecondary,
            style: StrokeStyle(lineWidth: metrics.scaled(15) / 10, lineCap: .round, lineJoin: .round)
        )
        .frame(width: metrics.size.menuIcon, height: metrics.size.menuIcon)
        .rotationEffect(.degrees(isOpen ? 180 : 0))
        .animation(reduceMotion ? nil : Theme.MenuMotion.chevronAnimation, value: isOpen)
        .accessibilityHidden(true)
        .formFieldIndicator()
    }
}

/// A mark drawn on a square grid `side` points wide, which scales with its frame.
private struct Polyline: Shape {
    let side: CGFloat
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        Path { $0.addLines(points) }
            .applying(CGAffineTransform(scaleX: rect.width / side, y: rect.height / side))
    }
}

/// A one-column form: the pitch of its rows and the margins around them.
struct FormColumn<Content: View>: View {
    @Environment(\.metrics) private var metrics
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: metrics.spacing.md * 3) { content }
            .padding(.horizontal, metrics.spacing.xxl * 2)
            .padding(.top, metrics.spacing.xl)
            .padding(.bottom, metrics.scaled(32))
    }
}

/// The checkboxes that close an editor, nearer to the row above, and why saving failed.
struct FormOptions<Content: View>: View {
    @Environment(\.metrics) private var metrics
    let error: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.md) {
            content
            if let error { FormError(text: error) }
        }
        .padding(.top, -metrics.spacing.md)
    }
}

/// A symbol in the slot every field keeps for one, so that the text beside it lines up.
struct FormSymbol: View {
    @Environment(\.metrics) private var metrics
    let name: String
    var size = Theme.Typography.menuSymbolSize

    var body: some View {
        SymbolImage(name: name, size: metrics.scaled(size))
            .frame(width: metrics.size.menuIcon)
            .accessibilityHidden(true)
    }
}

/// What went wrong with a form, or with one of its fields.
struct FormError: View {
    @Environment(\.metrics) private var metrics
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: metrics.spacing.xs) {
            FormSymbol(name: "exclamationmark.triangle", size: 12)
            Text(text)
                .font(metrics.typography.sectionHeader)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.Colors.destructive)
    }
}

/// A button at the end of a field: a rule sets it off, until it is active and fills instead.
private struct FormAccessory: ViewModifier {
    @Environment(\.metrics) private var metrics
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .frame(height: metrics.size.dialogButtonHeight)
            .background {
                RoundedRectangle(cornerRadius: metrics.radius.row, style: .continuous)
                    .fill(isActive ? Theme.Colors.selection : .clear)
                    .padding(metrics.spacing.xxs)
            }
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(isActive ? .clear : Theme.Colors.separator)
                    .frame(width: Theme.Size.hairline, height: metrics.scaled(20))
            }
    }
}

/// Drawn around the field instead of inside it, so that neither ring covers any of its fill.
private struct FormRing: ViewModifier {
    @Environment(\.metrics) private var metrics
    let cornerRadius: CGFloat
    let focused: Bool
    let isInvalid: Bool

    func body(content: Content) -> some View {
        let width = focused ? metrics.size.formFieldFocusStroke : Theme.Size.hairline
        content.overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .inset(by: -width)
                .strokeBorder(color, lineWidth: width)
                .allowsHitTesting(false)
        }
    }

    private var color: Color {
        if isInvalid { return Theme.Colors.destructive.opacity(focused ? 0.6 : 0.4) }
        return focused ? Theme.Colors.textPrimary.opacity(0.3) : Theme.Colors.border
    }
}

/// Moves the mark at a field's end into its `xl` padding, as the slot has blank room of its own.
private struct FormFieldIndicator: ViewModifier {
    @Environment(\.metrics) private var metrics

    func body(content: Content) -> some View {
        content.padding(.trailing, metrics.spacing.md - metrics.spacing.xl)
    }
}

extension EnvironmentValues {
    /// Set on a field whose value was refused, for the chrome around it.
    @Entry var isInvalidField = false
}

extension View {
    func formFieldIndicator() -> some View { modifier(FormFieldIndicator()) }

    func formAccessory(isActive: Bool) -> some View { modifier(FormAccessory(isActive: isActive)) }

    func formRing(cornerRadius: CGFloat, focused: Bool, isInvalid: Bool = false) -> some View {
        modifier(FormRing(cornerRadius: cornerRadius, focused: focused, isInvalid: isInvalid))
    }
}
