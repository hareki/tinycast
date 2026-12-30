import SwiftUI

/// Liquid Glass at the strength of Ardia's command bar, in Raycast's black.
struct PaletteMaterial: View {
    var body: some View {
        Color.clear.glassEffect(.regular.tint(Theme.Colors.paletteTint), in: Rectangle())
    }
}
