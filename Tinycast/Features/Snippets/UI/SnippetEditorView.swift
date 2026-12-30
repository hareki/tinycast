import SwiftUI

struct SnippetEditorView: View {
    @Bindable var editor: SnippetEditorSession
    let openMenuCorner: MenuPanelCorner?
    let openInputMenu: (PopoverMenuContent, MenuPanelCorner, Int) -> Void

    @Environment(SnippetCoordinator.self) private var coordinator
    @Environment(PaletteState.self) private var palette
    @Environment(\.metrics) private var metrics
    @State private var focusedField: SnippetEditorSession.Field?
    @FocusState private var focusedControl: SnippetEditorSession.Field?
    @State private var placeholderMenuFrame: CGRect = .zero

    var body: some View {
        ScrollView {
            HStack(alignment: .top, spacing: metrics.scaled(24)) {
                templateEditor
                properties
            }
            .padding(.horizontal, metrics.spacing.xxxl * 2)
            .padding(.top, metrics.spacing.xs)
            .padding(.bottom, metrics.spacing.md)
        }
        .scrollClipDisabled()
        .edgeDissolve()
        .disabled(editor.isSaving)
        .focusEffectDisabled()
        .task(id: palette.focusToken) {
            palette.noteEditingField(true)
            await Task.yield()
            guard !Task.isCancelled else { return }
            focusedField = editor.focusedField
        }
        .task(id: editor.isSaving) {
            if editor.isSaving { await coordinator.saveSnippet(editor) }
        }
        .onChange(of: editor.focusedField) { _, field in focusedField = field }
        .onChange(of: focusedField) { _, field in
            if let field { editor.focusedField = field }
            focusedControl = field == .enabled || field == .confirmation ? field : nil
        }
        .onChange(of: focusedControl) { _, field in
            if let field { focusedField = field }
        }
        .onDisappear {
            coordinator.editorDidClose(editor)
            palette.noteEditingField(false)
        }
    }

    private var templateEditor: some View {
        VStack(alignment: .leading, spacing: metrics.spacing.md) {
            fieldTitle(String(localized: "Snippet"))
            VStack(spacing: 0) {
                FormTextArea(
                    text: $editor.text, selection: $editor.selection, focused: focusBinding(.template),
                    minimumHeight: metrics.scaled(232),
                    label: String(localized: "Snippet template"), moveFocus: editor.advanceFocus
                )
                .accessibilityHint("Enter the text Tinycast expands.")
                HStack {
                    Spacer()
                    placeholderMenu
                }
                .padding(metrics.spacing.xs)
                .zIndex(1)
            }
            .formFieldChrome(focused: focusedField == .template)
            Text("Use placeholders for the clipboard, current date, arguments and more.")
                .font(metrics.typography.sectionHeader)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private var placeholderMenuCorner: MenuPanelCorner {
        .belowControl(placeholderMenuFrame)
    }

    private var placeholderMenu: some View {
        PlaceholderMenuButton(
            isOpen: openMenuCorner == placeholderMenuCorner, frame: $placeholderMenuFrame,
            action: showPlaceholderMenu)
    }

    private func showPlaceholderMenu() {
        let insertionSelection = editor.selection
        let groups: [(title: String, tokens: [String])] = [
            (String(localized: "Text"), ["{cursor}", "{clipboard}", "{selection}", "{uuid}"]),
            (String(localized: "Date & Time"), ["{date}", "{time}", "{datetime}", "{day}"]),
            (String(localized: "Arguments"), ["{argument name=\"Name\"}"]),
            (String(localized: "Snippets"), ["{snippet name=\"Name\"}"])
        ]
        let items = groups.flatMap { group in
            group.tokens.enumerated().map { index, token in
                PopoverMenuItem(
                    title: token, icon: .blank, sectionTitle: index == 0 ? group.title : nil,
                    startsSection: index == 0
                ) {
                    editor.selection = insertionSelection
                    editor.insert(token)
                    focusedField = .template
                }
            }
        }
        openInputMenu(PopoverMenuContent(items: items), placeholderMenuCorner, 0)
    }

    private var properties: some View {
        VStack(alignment: .leading, spacing: metrics.scaled(24)) {
            field(
                String(localized: "Name"), placeholder: String(localized: "Snippet name"),
                label: String(localized: "Snippet name"), text: $editor.name,
                focus: .name,
                hint: String(localized: "Required. Shown in the library and launcher."))
            field(
                String(localized: "Keyword"), placeholder: String(localized: "Optional, for example !notes"),
                label: String(localized: "Snippet keyword"), text: $editor.keyword,
                focus: .keyword, hint: String(localized: "Optional. Type this to expand the snippet.")
            )
            FormOptions(error: editor.errorMessage) {
                option(
                    String(localized: "Enabled"),
                    detail: String(localized: "Disabled snippets cannot be expanded."),
                    value: $editor.isEnabled, focus: .enabled)
                option(
                    String(localized: "Show confirmation"),
                    detail: String(localized: "Confirm on screen after this snippet is inserted."),
                    value: $editor.showsConfirmation, focus: .confirmation)
            }
        }
        .toggleStyle(.formCheckbox)
        .font(metrics.typography.rowTitle)
        .foregroundStyle(Theme.Colors.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func fieldTitle(_ title: String) -> some View {
        Text(title)
            .font(metrics.typography.sectionHeader)
            .foregroundStyle(Theme.Colors.textSecondary)
            .frame(minHeight: metrics.size.menuIcon, alignment: .top)
    }

    private func field(
        _ title: String, placeholder: String, label: String, text: Binding<String>,
        focus: SnippetEditorSession.Field, hint: String
    ) -> some View {
        VStack(alignment: .leading, spacing: metrics.spacing.md) {
            fieldTitle(title)
            FormTextInput(
                text: text, focused: focusBinding(focus), placeholder: placeholder,
                label: label, moveFocus: editor.advanceFocus
            )
            .frame(height: metrics.size.dialogButtonHeight)
            .formFieldChrome(focused: focusedField == focus)
            .accessibilityHint(hint)
        }
    }

    private func focusBinding(_ field: SnippetEditorSession.Field) -> Binding<Bool> {
        Binding(
            get: { focusedField == field },
            set: { value in
                if value { focusedField = field } else if focusedField == field { focusedField = nil }
            })
    }

    private func option(
        _ title: String, detail: String, value: Binding<Bool>, focus: SnippetEditorSession.Field
    ) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
                Text(title)
                Text(detail)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .focusable()
        .focused($focusedControl, equals: focus)
        .onKeyPress(.space) {
            value.wrappedValue.toggle()
            return .handled
        }
    }
}
