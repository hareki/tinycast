import AppKit
import SwiftUI
import Testing

@testable import Tinycast

extension PaletteSuite {
    /// Never made key, so a run cannot take the keyboard from whoever started it.
    @Suite("Spotlight Panel", .serialized)
    @MainActor
    struct SpotlightPalettePanelTests {
        private let panel = SpotlightPalettePanel(rootView: Color.clear)

        private func place(_ surface: CGRect) {
            let margin = SpotlightPalettePanel.margin
            panel.setFrame(surface.insetBy(dx: -margin, dy: -margin), display: false)
        }

        @Test func theSurfaceFillsTheWindowInsideItsMargin() throws {
            let surface = CGRect(x: 100, y: 100, width: 844, height: 577)
            place(surface)
            #expect(panel.surfaceFrame == surface)
            let view = try #require(panel.surfaceView)
            #expect(view.convert(view.bounds, to: nil).size == surface.size)
            #expect(view.convert(view.bounds, to: nil).minX == SpotlightPalettePanel.margin)
        }

        @Test func theMarginHoldsTheWidestSurfaceAtItsStretch() {
            for size in InterfaceSize.allCases {
                for stretch in [SpotlightPalettePanel.Stretch.bar, .sheet] {
                    #expect(
                        (stretch.width - 1) * size.metrics.size.panelWidth / 2 <= SpotlightPalettePanel.margin
                    )
                    #expect(
                        (stretch.height - 1) * size.metrics.size.panelHeight / 2
                            <= SpotlightPalettePanel.margin)
                }
            }
        }

        /// A control reports its frame in SwiftUI's global space, which is the whole window's.
        @Test func onlyAMenuBelowAControlMeasuresFromTheMargin() {
            place(CGRect(x: 100, y: 100, width: 844, height: 577))
            #expect(panel.anchorFrame(for: .belowControl(.zero)) == panel.frame)
            for corner in [MenuPanelCorner.bottomLeading, .bottomTrailing, .belowHeaderTrailing] {
                #expect(panel.anchorFrame(for: corner) == panel.surfaceFrame)
            }
        }

        @Test func appKitsOwnAnimationNeverPlaysOnTop() {
            panel.followMotion()
            #expect(panel.animationBehavior == .none)
        }

        @Test(.enabled(if: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion))
        func aLeavingPanelGivesUpTheKeyboardAndStaysPut() async throws {
            let surface = CGRect(x: -20_000, y: -20_000, width: 844, height: 577)
            place(surface)
            panel.orderFrontRegardless()
            #expect(panel.isPresented)
            #expect(panel.canBecomeKey)

            panel.orderOut(nil)
            #expect(!panel.isPresented)
            #expect(!panel.canBecomeKey)
            let bar = CGRect(x: -20_000, y: -20_000, width: 844, height: 68)
            place(bar)
            #expect(panel.surfaceFrame == surface)

            try await waitUntilGone()
            #expect(panel.canBecomeKey)
            #expect(panel.level == .palette)
            #expect(panel.surfaceFrame == bar)
        }

        /// A sunk palette may be covered, and fading would bring it to the front.
        @Test func aSunkPanelLeavesAtOnce() {
            place(CGRect(x: -20_000, y: -20_000, width: 844, height: 577))
            panel.level = .normal
            panel.orderFrontRegardless()
            panel.orderOut(nil)
            #expect(!panel.isVisible)
            #expect(!panel.isLeaving)
        }

        private func waitUntilGone() async throws {
            let deadline = ContinuousClock.now + .seconds(5)
            while panel.isLeaving, ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(10))
            }
            #expect(!panel.isVisible)
        }
    }
}
