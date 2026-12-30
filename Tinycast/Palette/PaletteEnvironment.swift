import SwiftUI

/// A stored environment value would freeze at panel-build time; a body re-reads under Observation.
private struct InterfaceMetricsScope: ViewModifier {
    let settings: AppSettings

    func body(content: Content) -> some View {
        let metrics = settings.interfaceSize.metrics
        content
            .font(metrics.typography.rowTitle)
            .tracking(0.1 * metrics.scale)
            // The system's own levels are dimmer: 85, 55 and 25 percent.
            .foregroundStyle(
                Theme.Colors.textPrimary, Theme.Colors.textSecondary, Theme.Colors.textTertiary
            )
            // Three levels would otherwise spread over the layers of a symbol.
            .symbolRenderingMode(.monochrome)
            .environment(\.metrics, metrics)
    }
}

extension View {
    /// Shared, so the ⌘K menu's own hosted hierarchy cannot drift from the palette's.
    func paletteEnvironment(_ core: AppCore) -> some View {
        self
            .modifier(InterfaceMetricsScope(settings: core.settings))
            .environment(core)
            .environment(core.settings)
            .environment(core.palette)
            .environment(core.widgets)
            .environment(core.appIndex)
            .environment(core.clipboardStore)
            .environment(core.favorites)
            .environment(core.visibility)
            .environment(core.aliases)
            .environment(core.fallbacks)
            .environment(core.calcHistory)
            .environment(core.currencyRates)
            .environment(core.emojiIndex)
            .environment(core.frequentEmoji)
            .environment(core.fileSearch)
            .environment(core.dictionary)
            .environment(core.menuSearch)
            .environment(core.windowSwitch)
            .environment(core.runningApps)
            .environment(core.hotKeys)
            .environment(core.uninstall)
            .environment(core.quicklinks)
            .environment(core.snippetsStore)
            .environment(core.calendarStore)
            .environment(core.meetingClock)
            .environment(core.updateCoordinator)
            .motionScope()
    }
}
