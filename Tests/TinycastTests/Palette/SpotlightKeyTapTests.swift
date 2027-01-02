import Carbon.HIToolbox
import CoreGraphics
import Testing

@testable import Tinycast

extension PaletteSuite {
    @Suite("Spotlight Key")
    @MainActor
    struct SpotlightKeyTapTests {
        private static let spotlightKey = 177

        private final class Presses {
            var count = 0
        }

        private let presses = Presses()
        private let tap: SpotlightKeyTap

        init() {
            let presses = presses
            tap = SpotlightKeyTap { presses.count += 1 }
        }

        /// True when the tap keeps the press, once any action it queued has run.
        private func press(
            _ keyCode: Int, flags: CGEventFlags = .maskSecondaryFn, isRepeat: Bool = false
        ) async throws -> Bool {
            let event = try #require(
                CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true))
            event.flags = flags
            event.setIntegerValueField(.keyboardEventAutorepeat, value: isRepeat ? 1 : 0)
            let isTaken = tap.takes(event)
            await Task {}.value
            return isTaken
        }

        @Test func everyPressIsTakenAndActedOn() async throws {
            #expect(try await press(Self.spotlightKey))
            #expect(presses.count == 1)
            #expect(try await press(Self.spotlightKey))
            #expect(presses.count == 2)
        }

        @Test func holdingTheKeyActsOnce() async throws {
            #expect(try await press(Self.spotlightKey))
            #expect(try await press(Self.spotlightKey, isRepeat: true))
            #expect(try await press(Self.spotlightKey, isRepeat: true))
            #expect(presses.count == 1)
        }

        @Test(arguments: [kVK_F4, kVK_Space, kVK_ANSI_A])
        func everyOtherKeyPassesThrough(_ keyCode: Int) async throws {
            #expect(try await press(keyCode) == false)
            #expect(try await press(keyCode, flags: .maskCommand) == false)
            #expect(presses.count == 0)
        }
    }
}
