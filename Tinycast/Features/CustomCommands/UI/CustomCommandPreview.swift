import SwiftUI

struct CustomCommandPreview: View {
    @Environment(HotKeyManager.self) private var hotKeys
    let command: CustomCommand?

    private func information(for command: CustomCommand) -> [InfoRow] {
        var rows = [
            InfoRow(
                label: String(localized: "Run In"),
                value: command.workingDirectory ?? String(localized: "Home folder")),
            InfoRow(
                label: String(localized: "Output"),
                value: command.showsOutput ? String(localized: "Show output") : String(localized: "Silent"))
        ]
        if !command.arguments.isEmpty {
            let arguments = command.arguments.enumerated().map { index, argument in
                let name = "\(CustomCommandArgument.fieldID(at: index)) · \(argument.name)"
                return argument.isOptional ? String(localized: "\(name) (optional)") : name
            }
            rows.append(
                InfoRow(label: String(localized: "Arguments"), value: arguments.joined(separator: ", ")))
        }
        if command.requiresConfirmation {
            rows.append(
                InfoRow(
                    label: String(localized: "Confirmation"),
                    value: String(localized: "Required before running")))
        }
        if let keycaps = hotKeys.binding(for: .customCommand(id: command.id))?.keycaps {
            rows.append(InfoRow(label: String(localized: "Shortcut"), value: keycaps.joined()))
        }
        return rows
    }

    var body: some View {
        if let command {
            DetailsPane(id: command.id) {
                DetailsText(text: command.command).id(command.id)
            } facts: {
                InfoSection(rows: information(for: command))
            }
        } else {
            Color.clear
        }
    }
}
