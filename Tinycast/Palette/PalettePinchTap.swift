import AppKit

private func palettePinchCallback(
    proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    let tap = Unmanaged<PalettePinchTap>.fromOpaque(userInfo).takeUnretainedValue()
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        MainActor.assumeIsolated { tap.wasDisabled() }
        return Unmanaged.passUnretained(event)
    }
    // The tap runs on the main run loop, so neither leaves this call.
    nonisolated(unsafe) let (event, proxy) = (event, proxy)
    let isTaken = MainActor.assumeIsolated { tap.takes(event, from: proxy) }
    return isTaken ? nil : Unmanaged.passUnretained(event)
}

/// Takes the Apps pinch from macOS, which still has to be on in its settings. See docs/fork.md.
@MainActor
final class PalettePinchTap: HealthCheckable {
    /// WindowManager covers every screen at this level while the desktop is showing.
    private static let showDesktopLevel = 18

    private unowned let coordinator: PaletteCoordinator
    private var session = PalettePinchSession()
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private var heldBack: [CGEvent] = []

    init(coordinator: PaletteCoordinator) {
        self.coordinator = coordinator
    }

    // The tap holds an unretained `self`, so it must not outlive it.
    isolated deinit {
        tearDown()
    }

    func install() {
        guard port == nil,
            let port = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                eventsOfInterest: 1 << PalettePinch.eventType, callback: palettePinchCallback,
                userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return }
        self.port = port
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    /// Also the retry once Accessibility is granted, as a refused tap is never created.
    func healthCheck() {
        if let port, !CFMachPortIsValid(port) { tearDown() }
        guard let port else { return install() }
        if !CGEvent.tapIsEnabled(tap: port) { wasDisabled() }
    }

    fileprivate func wasDisabled() {
        if let step = session.interrupt() { perform(step) }
        if let port { CGEvent.tapEnable(tap: port, enable: true) }
    }

    /// False leaves the event to macOS.
    fileprivate func takes(_ event: CGEvent, from proxy: CGEventTapProxy) -> Bool {
        guard let pinch = PalettePinch(event) else { return false }
        let step = session.step(
            pinch, isOpen: coordinator.isVisible, isDesktopShowing: { Self.isDesktopShowing })
        switch step {
        case .pass:
            heldBack.forEach { $0.tapPostEvent(proxy) }
            heldBack = []
            return false
        case .hold:
            if pinch.phase == .began { heldBack = [] }
            if let copy = event.copy() { heldBack.append(copy) }
        case .open, .follow, .settle:
            heldBack = []
            perform(step)
        }
        return true
    }

    private func perform(_ step: PalettePinchSession.Step) {
        switch step {
        case .pass, .hold: break
        case .open(let shown): coordinator.openPalette(heldAt: shown)
        case .follow(let shown): coordinator.holdPalette(at: shown)
        case .settle(let open): coordinator.releasePalette(open: open)
        }
    }

    private static var isDesktopShowing: Bool {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let listing = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]]
        else { return false }
        return listing.contains {
            $0[kCGWindowOwnerName as String] as? String == "WindowManager"
                && $0[kCGWindowLayer as String] as? Int == showDesktopLevel
        }
    }

    private func tearDown() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        source = nil
        if let port { CFMachPortInvalidate(port) }
        port = nil
    }
}
