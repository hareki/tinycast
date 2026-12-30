import SwiftUI

struct EventEditorView: View {
    @Bindable var editor: EventEditorSession
    let openMenuCorner: MenuPanelCorner?
    let openInputMenu: (PopoverMenuContent, MenuPanelCorner, Int) -> Void

    @Environment(CalendarCoordinator.self) private var coordinator
    @Environment(PaletteState.self) private var palette
    @Environment(\.metrics) private var metrics
    @State private var focusedField: EventEditorSession.Field?
    @FocusState private var focusedControl: EventEditorSession.Field?
    @State private var menuFrames: [EventEditorSession.Field: CGRect] = [:]

    var body: some View {
        ScrollView {
            FormColumn {
                FormRow("Title") {
                    FormTextInput(
                        text: $editor.draft.title, focused: titleFocused,
                        placeholder: String(localized: "Event title"),
                        label: String(localized: "Event title"), moveFocus: editor.advanceFocus
                    )
                    .frame(height: metrics.size.dialogButtonHeight)
                    .formFieldChrome(focused: focusedField == .title)
                }
                FormRow("Start") {
                    choice(
                        String(localized: "Start"), field: .start, icon: "clock",
                        selection: $editor.draft.startOffsetMinutes,
                        values: EventDraft.startOffsets,
                        label: { EventDraft.label(startOffset: $0, locale: .current) })
                }
                FormRow("Duration") {
                    choice(
                        String(localized: "Duration"), field: .duration, indicator: "clock",
                        selection: $editor.draft.durationMinutes,
                        values: EventDraft.durations,
                        label: { EventDraft.label(duration: $0, locale: .current) })
                }
                FormRow {
                    Text("The event will be added to your default calendar.")
                        .font(metrics.typography.sectionHeader)
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, -metrics.spacing.xl)
            }
            .font(metrics.typography.rowTitle)
            .foregroundStyle(Theme.Colors.textPrimary)
        }
        .scrollClipDisabled()
        .edgeDissolve()
        .focusEffectDisabled()
        .task(id: palette.focusToken) {
            palette.noteEditingField(true)
            await Task.yield()
            guard !Task.isCancelled else { return }
            focusedField = editor.focusedField
        }
        .onChange(of: editor.focusedField) { _, field in focusedField = field }
        .onChange(of: focusedField) { _, field in
            if let field { editor.focusedField = field }
            focusedControl = field == .title ? nil : field
        }
        .onChange(of: focusedControl) { _, field in
            if let field { focusedField = field }
        }
        .onDisappear {
            coordinator.editorDidClose(editor)
            palette.noteEditingField(false)
        }
    }

    private var titleFocused: Binding<Bool> {
        Binding(
            get: { focusedField == .title },
            set: { value in
                if value { focusedField = .title } else if focusedField == .title { focusedField = nil }
            })
    }

    private func choice(
        _ title: String, field: EventEditorSession.Field, icon: String? = nil, indicator: String? = nil,
        selection: Binding<Int>,
        values: [Int], label: @escaping (Int) -> String
    ) -> some View {
        let frame = menuFrames[field] ?? .zero
        let isOpen = openMenuCorner == .belowControl(frame)
        let open = {
            let items = values.map { value in
                PopoverMenuItem(title: label(value), icon: .blank) { selection.wrappedValue = value }
            }
            openInputMenu(
                PopoverMenuContent(items: items), .belowControl(frame),
                values.firstIndex(of: selection.wrappedValue) ?? 0)
        }
        return HStack(spacing: metrics.spacing.md) {
            if let icon { FormSymbol(name: icon) }
            Text(label(selection.wrappedValue))
            Spacer()
            if let indicator {
                FormSymbol(name: indicator)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .formFieldIndicator()
            } else {
                FormChevron(isOpen: isOpen)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, metrics.spacing.xl)
        .frame(height: metrics.size.dialogButtonHeight)
        .contentShape(.rect)
        .onTapGesture(perform: open)
        .focusable()
        .focused($focusedControl, equals: field)
        .onKeyPress(keys: [.return, .space, .downArrow]) { _ in
            open()
            return .handled
        }
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            menuFrames[field] = $0
        }
        .formFieldChrome(focused: focusedField == field || isOpen)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(label(selection.wrappedValue))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
    }
}
