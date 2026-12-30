import AppKit
import SwiftUI

/// The palette as Spotlight shows it: it springs into place, then blurs and widens away.
final class SpotlightPalettePanel: PalettePanel {
    /// The size the surface comes from and leaves for, relative to its own.
    struct Stretch {
        let width: CGFloat
        let height: CGFloat
        /// Of the spring on the way in; the height always bounces by 0.32.
        let widthBounce: CGFloat

        /// Spotlight before it has results.
        static let bar = Stretch(width: 1.12, height: 0.95, widthBounce: 0.41)
        /// Spotlight with results.
        static let sheet = Stretch(width: 1.12, height: 1.12, widthBounce: 0.32)
    }

    /// Transparent room for the widest stretch, which also keeps the title bar off the header.
    static let margin: CGFloat = 72

    var stretch = Stretch.sheet
    /// Still fading on screen, though AppKit already handed its keyboard on.
    private(set) var isLeaving = false
    /// Where the palette moved while it was leaving; it fades where it was.
    private var heldFrame: CGRect?
    private var fade: Fade?
    private var clock: CADisplayLink?

    /// What callers mean by visible: a leaving palette no longer counts.
    var isPresented: Bool { isVisible && !isLeaving }

    /// The palette as the user sees it, without the margin.
    var surfaceFrame: CGRect { frame.insetBy(dx: Self.margin, dy: Self.margin) }

    var surfaceView: NSView? { contentView?.subviews.first }

    /// What a menu hangs off: a control reports its frame in the whole window, margin included.
    func anchorFrame(for corner: MenuPanelCorner) -> CGRect {
        if case .belowControl = corner { return frame }
        return surfaceFrame
    }

    override init<Content: View>(rootView: Content) {
        super.init(rootView: EmptyView())
        // AppKit gives only titled windows the deep shadow that Spotlight has.
        styleMask.insert(.titled)
        let surface = SurfaceView(rootView: rootView)
        surface.wantsLayer = true
        // The controller owns the frame, as in `PalettePanel`.
        surface.sizingOptions = []
        let container = NSView(frame: CGRect(origin: .zero, size: frame.size))
        contentView = container
        surface.frame = container.bounds.insetBy(dx: Self.margin, dy: Self.margin)
        surface.autoresizingMask = [.width, .height]
        container.addSubview(surface)
    }

    // MARK: - Showing and hiding

    override func makeKeyAndOrderFront(_ sender: Any?) {
        guard !isPresented else {
            super.makeKeyAndOrderFront(sender)
            return
        }
        // At rest off screen, the last exit stays on the layer, and must not be picked up again.
        let origin = isLeaving ? currentStretch : nil
        let animated = Self.animates
        if !isLeaving {
            if animated { alphaValue = 0 }
            blur = 0
        }
        stopLeaving()
        super.makeKeyAndOrderFront(sender)
        // Draws the content first, which would otherwise use up the start of the fade.
        CATransaction.flush()
        transition(from: origin, animated: animated)
    }

    /// Hides for real, so AppKit moves the keyboard on at once, then returns to fade without it.
    override func orderOut(_ sender: Any?) {
        guard !isLeaving else { return }
        let origin = currentStretch
        // A sunk palette may be covered, and coming back to fade would raise it.
        let animated = isVisible && level == .palette && Self.animates
        super.orderOut(sender)
        guard animated else { return }
        isLeaving = true
        // HUDs share the palette's level, and one may be showing over it.
        level = .paletteDropGuide
        orderFrontRegardless()
        transition(from: origin, animated: true)
    }

    /// Catches up with what changed while the palette was fading.
    private func stopLeaving() {
        isLeaving = false
        surfaceView?.needsLayout = true
        guard let frame = heldFrame else { return }
        heldFrame = nil
        setFrame(frame, display: true)
    }

    // MARK: - Motion

    private static let stretching = "stretching"
    private static let stretchPaths = [
        "transform.scale.x", "transform.scale.y", "transform.translation.x", "transform.translation.y"
    ]
    /// A private NSWindow property.
    private static let blurRadius = "contentBlurRadius"
    private static let canBlur = instancesRespond(to: Selector(("_setContentBlurRadius:")))

    private static var animates: Bool {
        Motion.isEnabled && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private struct Fade {
        let alpha: CGFloat
        let blur: CGFloat
        var start: CFTimeInterval?

        static let alphaSpring = Spring(duration: 0.28, bounce: 0.41)
        static let blurSpring = Spring(duration: 0.51, bounce: 0.05)
        /// When the opacity first arrives; its spring only swings around the target after that.
        static let duration: CFTimeInterval = 0.1215
    }

    private var blur: CGFloat = 0 {
        didSet { if Self.canBlur { setValue(blur, forKey: Self.blurRadius) } }
    }

    /// Spotlight's springs, except that an interrupted transition goes on from where it is.
    private func transition(from origin: [String: CGFloat]?, animated: Bool) {
        clock?.invalidate()
        fade = Fade(alpha: alphaValue, blur: blur)
        // AppKit ends its own window animations early whenever it takes the window for hidden.
        clock = animated ? (screen ?? .main)?.displayLink(target: self, selector: #selector(step)) : nil
        guard let clock else {
            surfaceView?.layer?.removeAnimation(forKey: Self.stretching)
            finishFade()
            return
        }
        stretchSurface(from: origin)
        clock.add(to: .main, forMode: .common)
    }

    /// Counts from the first frame, so work that holds up the main thread cannot swallow the fade.
    @objc private func step(_ clock: CADisplayLink) {
        guard let fade else { return }
        let start = fade.start ?? clock.timestamp
        self.fade?.start = start
        let time = clock.targetTimestamp - start
        guard time < Fade.duration else {
            finishFade()
            return
        }
        alphaValue = Fade.alphaSpring.value(
            fromValue: fade.alpha, toValue: isLeaving ? 0 : 1, initialVelocity: 0, time: time)
        blur = Fade.blurSpring.value(
            fromValue: fade.blur, toValue: isLeaving ? 25 : 0, initialVelocity: 0, time: time)
    }

    private func finishFade() {
        clock?.invalidate()
        clock = nil
        fade = nil
        if isLeaving {
            alphaValue = 0
            super.orderOut(nil)
            level = .palette
            stopLeaving()
        } else {
            alphaValue = 1
            blur = 0
        }
    }

    /// Where a stretch in progress has got to; nil at rest.
    private var currentStretch: [String: CGFloat]? {
        guard let layer = surfaceView?.layer, layer.animation(forKey: Self.stretching) != nil,
            let current = layer.presentation()
        else { return nil }
        return Self.stretchPaths.reduce(into: [:]) { values, path in
            values[path] = current.value(forKeyPath: path) as? CGFloat
        }
    }

    private func stretchSurface(from origin: [String: CGFloat]?) {
        guard let layer = surfaceView?.layer else { return }
        // View layers are anchored in a corner, so the center has to be moved back.
        let stretched: [String: CGFloat] = [
            "transform.scale.x": stretch.width,
            "transform.scale.y": stretch.height,
            "transform.translation.x": (1 - stretch.width) * layer.bounds.width / 2,
            "transform.translation.y": (1 - stretch.height) * layer.bounds.height / 2
        ]
        let springs = Self.stretchPaths.map { path in
            let spring =
                isLeaving
                ? CASpringAnimation(perceptualDuration: 0.45, bounce: 0.05)
                : CASpringAnimation(
                    perceptualDuration: 0.28, bounce: path.hasSuffix("x") ? stretch.widthBounce : 0.32)
            let rest: CGFloat = path.contains("scale") ? 1 : 0
            spring.keyPath = path
            spring.fromValue = origin?[path] ?? (isLeaving ? rest : stretched[path])
            spring.toValue = isLeaving ? stretched[path] : rest
            return spring
        }
        let group = CAAnimationGroup()
        group.animations = springs
        group.duration = springs.map(\.duration).max() ?? 0
        layer.add(group, forKey: Self.stretching)
    }

    // MARK: - Window behavior

    override var canBecomeKey: Bool { !isLeaving }
    override var canBecomeMain: Bool { !isLeaving }

    /// `followMotion` would play AppKit's own animation on top of this one.
    override var animationBehavior: NSWindow.AnimationBehavior {
        didSet { super.animationBehavior = .none }
    }

    /// A click on a leaving palette must not run a row twice.
    override func sendEvent(_ event: NSEvent) {
        guard !isLeaving else { return }
        super.sendEvent(event)
    }

    /// The stretch was measured against the old size, as when typing expands a bar just shown.
    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        guard !isLeaving else {
            heldFrame = frameRect
            return
        }
        if frameRect.size != frame.size { surfaceView?.layer?.removeAnimation(forKey: Self.stretching) }
        super.setFrame(frameRect, display: flag)
    }

    /// Only the surface has to stay on screen; AppKit would push the margin below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    /// A private NSWindow property. Glass would turn inactive for the exit without it.
    @objc(hasKeyAppearance) dynamic var drawsAsKeyWindow: Bool { true }
}

/// Hiding resets the palette at once, so a leaving one keeps drawing what it last showed.
private final class SurfaceView<Content: View>: NSHostingView<Content> {
    override func layout() {
        guard (window as? SpotlightPalettePanel)?.isLeaving != true else { return }
        super.layout()
    }
}
