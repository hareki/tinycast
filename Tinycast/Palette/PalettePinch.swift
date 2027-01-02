import CoreGraphics

/// One event of the pinch that macOS opens Apps with, or of the spread that shows the desktop.
struct PalettePinch: Equatable, Sendable {
    enum Phase: Int64, Sendable {
        case began = 1
        case changed = 2
        case ended = 4
        case cancelled = 8
    }

    let phase: Phase
    /// How far the fingers have moved since they landed: above zero pinched in, below it spread.
    let progress: CGFloat
}

extension CGEventField {
    fileprivate static let gesture = CGEventField(rawValue: 110)!
    fileprivate static let motion = CGEventField(rawValue: 123)!
    fileprivate static let progress = CGEventField(rawValue: 124)!
    fileprivate static let phase = CGEventField(rawValue: 132)!
    fileprivate static let isInverted = CGEventField(rawValue: 136)!
}

extension PalettePinch {
    /// Private: what macOS sends for the gestures its Dock used to handle.
    static let eventType: UInt32 = 30

    private static let dockSwipe: Int64 = 23
    private static let pinchMotion: Int64 = 3

    /// Nil for any other event, such as a swipe between spaces.
    init?(_ event: CGEvent) {
        guard event.type.rawValue == Self.eventType,
            event.getIntegerValueField(.gesture) == Self.dockSwipe,
            event.getIntegerValueField(.motion) == Self.pinchMotion,
            let phase = Phase(rawValue: event.getIntegerValueField(.phase))
        else { return nil }
        let progress = event.getDoubleValueField(.progress)
        // Natural scrolling flips the sign that macOS reports.
        let isInverted = event.getIntegerValueField(.isInverted) != 0
        self.init(phase: phase, progress: isInverted ? progress : -progress)
    }
}
