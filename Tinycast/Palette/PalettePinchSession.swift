import CoreGraphics

/// One pinch from landing to lift: whose it is, and how far in it holds the palette.
struct PalettePinchSession {
    enum Step: Equatable {
        /// macOS gets the event, after those held back before it.
        case pass
        /// Kept back while the direction is unknown: macOS gets stuck on half a gesture.
        case hold
        case open(at: CGFloat)
        case follow(CGFloat)
        case settle(open: Bool)
    }

    private enum Owner {
        case undecided
        case macOS
        case opening
        case closing
    }

    private var owner = Owner.macOS
    /// Towards the other end, from 0 where the gesture started.
    private var travel: CGFloat = 0

    mutating func step(
        _ pinch: PalettePinch, isOpen: Bool, isDesktopShowing: () -> Bool
    ) -> Step {
        if pinch.phase == .began { owner = .undecided }
        let isMoving = pinch.phase == .began || pinch.phase == .changed
        switch owner {
        case .undecided:
            guard isMoving, pinch.progress != 0 else { return .hold }
            owner = Self.owner(
                pinchingIn: pinch.progress > 0, isOpen: isOpen, isDesktopShowing: isDesktopShowing)
            guard owner != .macOS else { return .pass }
            travel = travel(of: pinch)
            return owner == .opening ? .open(at: shown) : .follow(shown)
        case .macOS:
            return .pass
        case .opening, .closing:
            guard isMoving else {
                defer { owner = .macOS }
                return settle(cancelled: pinch.phase == .cancelled)
            }
            travel = travel(of: pinch)
            return .follow(shown)
        }
    }

    private static func owner(
        pinchingIn: Bool, isOpen: Bool, isDesktopShowing: () -> Bool
    ) -> Owner {
        // The same pinch brings the windows back from Show Desktop.
        if pinchingIn, isDesktopShowing() { return .macOS }
        if isOpen { return .closing }
        return pinchingIn ? .opening : .macOS
    }

    /// The events stopped coming, so nothing else would bring a held palette to rest.
    mutating func interrupt() -> Step? {
        defer { owner = .macOS }
        return owner == .opening || owner == .closing ? settle(cancelled: false) : nil
    }

    // MARK: - Spotlight's numbers

    /// The travel it takes to finish once the fingers lift; their speed does not count.
    private static let commitment: CGFloat = 0.2
    private static let slack: CGFloat = 0.5
    private static let give: CGFloat = 0.7
    private static let openingTravel: CGFloat = 0.8

    private func settle(cancelled: Bool) -> Step {
        let finishes = !cancelled && travel > Self.commitment
        return .settle(open: finishes == (owner == .opening))
    }

    private var shown: CGFloat {
        owner == .opening
            ? Self.rubberBanded(travel / Self.openingTravel) : 1 - Self.rubberBanded(travel)
    }

    private func travel(of pinch: PalettePinch) -> CGFloat {
        min(max(owner == .opening ? pinch.progress : -pinch.progress, -Self.slack), 1 + Self.slack)
    }

    /// Resists more the further it is pulled past either end.
    private static func rubberBanded(_ value: CGFloat) -> CGFloat {
        let end = min(max(value, 0), 1)
        let excess = abs(value - end)
        let stretch = give * (1 - 1 / (excess / give + 1))
        return value > end ? end + stretch : end - stretch
    }
}
