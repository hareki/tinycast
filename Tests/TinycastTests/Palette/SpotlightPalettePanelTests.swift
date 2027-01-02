import AppKit
import SwiftUI
import Testing

@testable import Tinycast

extension PaletteSuite {
    /// Never made key, so a run cannot take the keyboard from whoever started it.
    @Suite("Spotlight Panel", .serialized)
    @MainActor
    struct SpotlightPalettePanelTests {
        /// Past every display, so a run never flashes a window.
        private static let offScreen = CGRect(x: -20_000, y: -20_000, width: 844, height: 577)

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
            let furthestPull = 1.292
            for size in InterfaceSize.allCases {
                for stretch in [SpotlightPalettePanel.Stretch.bar, .sheet] {
                    let width = (stretch.width - 1) * size.metrics.size.panelWidth / 2
                    let height = (stretch.height - 1) * size.metrics.size.panelHeight / 2
                    #expect(width * furthestPull <= SpotlightPalettePanel.margin)
                    #expect(height * furthestPull <= SpotlightPalettePanel.margin)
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
            let surface = Self.offScreen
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
            place(Self.offScreen)
            panel.level = .normal
            panel.orderFrontRegardless()
            panel.orderOut(nil)
            #expect(!panel.isVisible)
            #expect(!panel.isLeaving)
        }

        @Test(.enabled(if: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion))
        func aHeldPanelStaysWhereTheFingersStopWithoutTheKeyboard() async throws {
            panel.hold(at: 0.5)
            place(Self.offScreen)
            panel.makeKeyAndOrderFront(nil)
            #expect(panel.isPresented)
            #expect(!panel.isKeyWindow)
            try await Task.sleep(for: .milliseconds(300))
            #expect(panel.alphaValue == 0.5)
            let pose = try #require(panel.surfaceView?.layer?.presentation())
            #expect(abs(pose.affineTransform().a - 1.06) < 0.001)

            panel.hold(at: 1.25)
            try await Task.sleep(for: .milliseconds(100))
            #expect(panel.alphaValue == 1)
            let pulled = try #require(panel.surfaceView?.layer?.presentation())
            #expect(abs(pulled.affineTransform().a - 0.97) < 0.001)

            panel.orderOut(nil)
            #expect(!panel.isPresented)
            try await waitUntilGone()
            #expect(panel.alphaValue == 0)
        }

        @Test(.enabled(if: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion))
        func fingersBlurItOnItsWayOutOnly() throws {
            place(Self.offScreen)
            panel.hold(at: 0)
            panel.makeKeyAndOrderFront(nil)
            panel.hold(at: 0.5)
            #expect(try blurRadius == 0)
            panel.level = .normal
            panel.orderOut(nil)

            panel.orderFrontRegardless()
            panel.hold(at: 0.5)
            #expect(try blurRadius == 12.5)
        }

        /// A dialog over the palette closes, and loses what was typed in it, once it is not key.
        @Test func anOpenPanelLeavesTheKeyboardAloneWhenItSettles() {
            place(Self.offScreen)
            panel.orderFrontRegardless()
            panel.hold(at: 1.2)
            panel.settle()
            #expect(!panel.isKeyWindow)
            panel.level = .normal
            panel.orderOut(nil)
        }

        private var blurRadius: Double {
            get throws { try #require(panel.value(forKey: "contentBlurRadius") as? Double) }
        }

        @Test(.enabled(if: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion))
        func aPinchDuringTheExitStartsOver() {
            place(Self.offScreen)
            panel.orderFrontRegardless()
            panel.orderOut(nil)
            #expect(panel.isLeaving)
            panel.hold(at: 0)
            #expect(!panel.isVisible)
            #expect(!panel.isLeaving)
            #expect(panel.level == .palette)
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
