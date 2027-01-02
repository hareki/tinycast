import CoreGraphics
import Foundation

private func spotlightKeyCallback(
    proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo, type == .keyDown else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<SpotlightKeyTap>.fromOpaque(userInfo).takeUnretainedValue()
    return tap.takes(event) ? nil : Unmanaged.passUnretained(event)
}

/// Takes the Spotlight key from macOS for as long as the app runs. See docs/fork.md.
@MainActor
final class SpotlightKeyTap: HealthCheckable {
    /// F4 without fn; with it, the key sends F4's own code.
    private nonisolated static let keyCode: Int64 = 177

    private let onPress: @MainActor @Sendable () -> Void
    private var port: CFMachPort?

    init(onPress: @escaping @MainActor @Sendable () -> Void) {
        self.onPress = onPress
    }

    func install() {
        guard port == nil,
            let port = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                eventsOfInterest: 1 << CGEventType.keyDown.rawValue, callback: spotlightKeyCallback,
                userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return }
        self.port = port
        // Made here, then used only by the thread below.
        nonisolated(unsafe) let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        // Every keystroke waits for this tap, so a busy main thread must not hold it up.
        let thread = Thread { [self] in
            withExtendedLifetime(self) {
                CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .defaultMode)
                CFRunLoopRun()
            }
        }
        thread.name = "com.tinycast.spotlight-key"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    /// Also the retry once Accessibility is granted, as a refused tap is never created.
    func healthCheck() {
        guard let port else { return install() }
        if CGEvent.tapIsEnabled(tap: port) { return }
        CGEvent.tapEnable(tap: port, enable: true)
        if CGEvent.tapIsEnabled(tap: port) { return }
        // macOS can drop a tap whose access is revoked; the next check then makes a new one.
        CFMachPortInvalidate(port)
        self.port = nil
    }

    /// False leaves the key press to macOS and the app in front.
    nonisolated func takes(_ press: CGEvent) -> Bool {
        guard press.getIntegerValueField(.keyboardEventKeycode) == Self.keyCode else { return false }
        if press.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
            Task { @MainActor in onPress() }
        }
        return true
    }
}
