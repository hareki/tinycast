import CoreGraphics
import Testing

@testable import Tinycast

extension PaletteSuite {
    @Suite("Pinch")
    struct PalettePinchTests {
        private typealias Step = PalettePinchSession.Step

        /// One gesture: a start at the first progress, a move to each other one, then the lift.
        private static func steps(
            _ progress: [CGFloat], isOpen: Bool = false, isDesktopShowing: Bool = false,
            lift: PalettePinch.Phase = .ended
        ) -> [Step] {
            var session = PalettePinchSession()
            return steps(
                progress, isOpen: isOpen, isDesktopShowing: isDesktopShowing, lift: lift, in: &session)
        }

        private static func steps(
            _ progress: [CGFloat], isOpen: Bool, isDesktopShowing: Bool = false,
            lift: PalettePinch.Phase = .ended, in session: inout PalettePinchSession
        ) -> [Step] {
            let moves = progress.enumerated().map { index, progress in
                PalettePinch(phase: index == 0 ? .began : .changed, progress: progress)
            }
            let end = PalettePinch(phase: lift, progress: progress.last ?? 0)
            return (moves + [end]).map {
                rounded(session.step($0, isOpen: isOpen, isDesktopShowing: { isDesktopShowing }))
            }
        }

        private static func rounded(_ step: Step) -> Step {
            func round(_ shown: CGFloat) -> CGFloat { (shown * 1000).rounded() / 1000 }
            return switch step {
            case .open(let shown): .open(at: round(shown))
            case .follow(let shown): .follow(round(shown))
            case .pass, .hold, .settle: step
            }
        }

        /// Spotlight is all the way in at 0.8, then gives less and less.
        @Test func aPinchOpensThePaletteAndPullsItPastItsEnd() {
            #expect(
                Self.steps([0, 0.2, 0.4, 0.4, 0.8, 1, 1.5, 2])
                    == [
                        .hold, .open(at: 0.25), .follow(0.5), .follow(0.5), .follow(1), .follow(1.184),
                        .follow(1.389), .follow(1.389), .settle(open: true)
                    ])
        }

        @Test func aSpreadClosesAnOpenPalette() {
            #expect(
                Self.steps([-0.1, -0.5, -1, -2], isOpen: true)
                    == [.follow(0.9), .follow(0.5), .follow(0), .follow(-0.292), .settle(open: false)])
        }

        @Test func aPinchOnAnOpenPaletteGivesAndSpringsBack() {
            #expect(
                Self.steps([0.25, 0.5, 1.5], isOpen: true)
                    == [.follow(1.184), .follow(1.292), .follow(1.292), .settle(open: true)])
        }

        @Test func aFifthOfTheWayIsEnoughToFinish() {
            #expect(Self.steps([0.1, 0.2]).last == .settle(open: false))
            #expect(Self.steps([0.1, 0.21]).last == .settle(open: true))
            #expect(Self.steps([-0.1, -0.2], isOpen: true).last == .settle(open: true))
            #expect(Self.steps([-0.1, -0.21], isOpen: true).last == .settle(open: false))
        }

        @Test func aGestureCanTurnBack() {
            #expect(Self.steps([0.1, 0.8, 0.1]).last == .settle(open: false))
            #expect(Self.steps([-0.1, -0.8, -0.1], isOpen: true).last == .settle(open: true))
        }

        @Test func aCancelledGestureGoesBackToWhereItStarted() {
            #expect(Self.steps([0.1, 0.8], lift: .cancelled).last == .settle(open: false))
            #expect(Self.steps([-0.1, -0.8], isOpen: true, lift: .cancelled).last == .settle(open: true))
        }

        @Test func aSpreadWithoutThePaletteIsLeftToMacOS() {
            #expect(Self.steps([0, 0, -0.25, -0.5]) == [.hold, .hold, .pass, .pass, .pass])
        }

        @Test func aPinchBringsTheWindowsBackFromShowDesktop() {
            for isOpen in [false, true] {
                #expect(
                    Self.steps([0, 0.25, 0.5], isOpen: isOpen, isDesktopShowing: true)
                        == [.hold, .pass, .pass, .pass])
            }
        }

        @Test func aSpreadClosesAPaletteOverTheDesktop() {
            #expect(
                Self.steps([-0.1, -0.5], isOpen: true, isDesktopShowing: true)
                    == [.follow(0.9), .follow(0.5), .settle(open: false)])
        }

        /// The app keeps one session for its whole life.
        @Test func everyGestureStartsAfresh() {
            var session = PalettePinchSession()
            let pinch: [Step] = [.open(at: 0.25), .follow(1), .settle(open: true)]
            let spread: [Step] = [.follow(0.9), .follow(0.5), .settle(open: false)]
            #expect(Self.steps([0.2, 0.8], isOpen: false, in: &session) == pinch)
            #expect(Self.steps([-0.1, -0.5], isOpen: true, in: &session) == spread)
            #expect(Self.steps([-0.1, -0.5], isOpen: false, in: &session) == [.pass, .pass, .pass])
            #expect(Self.steps([0.2, 0.8], isOpen: false, in: &session) == pinch)
        }

        /// As when the lift of the gesture before never arrived.
        @Test func aNewStartReplacesAnUnfinishedGesture() {
            var session = PalettePinchSession()
            let start = PalettePinch(phase: .began, progress: -0.5)
            _ = session.step(start, isOpen: true, isDesktopShowing: { false })
            #expect(Self.steps([0.2], isOpen: false, in: &session).first == .open(at: 0.25))
        }

        @Test func aGestureAlreadyUnderWayIsLeftToMacOS() {
            var session = PalettePinchSession()
            let move = PalettePinch(phase: .changed, progress: 0.5)
            #expect(session.step(move, isOpen: false, isDesktopShowing: { false }) == .pass)
        }

        /// Nothing would follow it, so a palette opened by the lift would stay half open.
        @Test func aLiftAloneOpensNothing() {
            var session = PalettePinchSession()
            let start = PalettePinch(phase: .began, progress: 0)
            let lift = PalettePinch(phase: .ended, progress: 0.5)
            #expect(session.step(start, isOpen: false, isDesktopShowing: { false }) == .hold)
            #expect(session.step(lift, isOpen: false, isDesktopShowing: { false }) == .hold)
        }

        @Test func anInterruptedGestureComesToRest() {
            for (progress, open) in [(0.1, false), (0.75, true), (-0.1, true), (-0.75, false)] {
                var session = PalettePinchSession()
                let start = PalettePinch(phase: .began, progress: progress)
                _ = session.step(start, isOpen: progress < 0, isDesktopShowing: { false })
                #expect(session.interrupt() == .settle(open: open))
                #expect(session.interrupt() == nil)
                let move = PalettePinch(phase: .changed, progress: progress)
                #expect(session.step(move, isOpen: open, isDesktopShowing: { false }) == .pass)
            }
        }

        @Test func aFinishedGestureHasNothingToInterrupt() {
            for (progress, isOpen) in [(0.75, false), (-0.75, true)] {
                var session = PalettePinchSession()
                _ = Self.steps([progress], isOpen: isOpen, in: &session)
                #expect(session.interrupt() == nil)
            }
        }

        // MARK: - Reading events

        private func event(
            type: UInt32 = 30, gesture: Int64 = 23, motion: Int64 = 3, phase: Int64 = 2,
            isInverted: Int64 = 1
        ) throws -> CGEvent {
            let event = try #require(CGEvent(source: nil))
            event.type = try #require(CGEventType(rawValue: type))
            let fields: [(UInt32, Int64)] = [
                (110, gesture), (123, motion), (132, phase), (136, isInverted)
            ]
            for (field, value) in fields {
                event.setIntegerValueField(try #require(CGEventField(rawValue: field)), value: value)
            }
            event.setDoubleValueField(try #require(CGEventField(rawValue: 124)), value: 0.25)
            return event
        }

        @Test func readsAPinchWithNaturalScrollingOnOrOff() throws {
            #expect(PalettePinch(try event()) == PalettePinch(phase: .changed, progress: 0.25))
            #expect(
                PalettePinch(try event(isInverted: 0)) == PalettePinch(phase: .changed, progress: -0.25))
        }

        @Test func readsEveryPhase() throws {
            let phases: [(Int64, PalettePinch.Phase)] = [
                (1, .began), (2, .changed), (4, .ended), (8, .cancelled)
            ]
            for (value, phase) in phases {
                #expect(PalettePinch(try event(phase: value))?.phase == phase)
            }
        }

        @Test func ignoresEveryOtherEvent() throws {
            #expect(PalettePinch(try event(type: 29)) == nil)
            #expect(PalettePinch(try event(gesture: 8)) == nil)
            #expect(PalettePinch(try event(motion: 1)) == nil)
            #expect(PalettePinch(try event(phase: 128)) == nil)
        }
    }
}
