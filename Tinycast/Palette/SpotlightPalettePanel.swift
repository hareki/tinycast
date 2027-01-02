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

    /// What fingers on the trackpad make of it.
    private struct Hold {
        /// 0 is gone, 1 at rest, and it gives a bit past both.
        let shown: CGFloat
        let wasOpen: Bool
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
    private var held: Hold?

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
        // The keyboard stays where it is until the fingers let go.
        if let held {
            apply(held)
            return orderFrontRegardless()
        }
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
        transition(from: origin, with: .entry(stretch), animated: animated)
    }

    /// Hides for real, so AppKit moves the keyboard on at once, then returns to fade without it.
    override func orderOut(_ sender: Any?) {
        guard !isLeaving else { return }
        let origin = currentStretch
        let springs = held == nil ? Springs.exit : .release
        held = nil
        // A sunk palette may be covered, and coming back to fade would raise it.
        let animated = isVisible && level == .palette && Self.animates
        super.orderOut(sender)
        guard animated else { return }
        isLeaving = true
        // HUDs share the palette's level, and one may be showing over it.
        level = .paletteDropGuide
        orderFrontRegardless()
        transition(from: origin, with: springs, animated: true)
    }

    /// Fades and stretches with the fingers, and stays where they stop.
    func hold(at shown: CGFloat) {
        // A menu is a window of its own, and would stay behind in full.
        onDismissMenu?()
        if isLeaving { finishFade() } else { stopFade() }
        let held = Hold(shown: shown, wasOpen: held?.wasOpen ?? isVisible)
        self.held = held
        apply(held)
    }

    private func apply(_ held: Hold) {
        alphaValue = min(max(held.shown, 0), 1)
        // Reduce Motion keeps the fade alone.
        guard Self.animates else { return }
        // Like Spotlight, which is sharp on its way in.
        blur = held.wasOpen ? Self.exitBlur * (1 - alphaValue) : 0
        holdStretch(at: held.shown)
    }

    /// The fingers let go: it springs the rest of the way in.
    func settle() {
        guard let held else { return }
        let origin = currentStretch
        self.held = nil
        // One that was open already may have left the keyboard to a dialog of its own.
        if !held.wasOpen { super.makeKeyAndOrderFront(nil) }
        transition(from: origin, with: .release, animated: Self.animates)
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
    /// A private NSWindow property.
    private static let blurRadius = "contentBlurRadius"
    private static let exitBlur: CGFloat = 25
    private static let canBlur = instancesRespond(to: Selector(("_setContentBlurRadius:")))

    private static var animates: Bool {
        Motion.isEnabled && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// Spotlight's, for a move that nothing holds.
    private struct Springs {
        var alpha = Spring(duration: 0.28, bounce: 0.41)
        var blur = Spring(duration: 0.51, bounce: 0.05)
        /// When the opacity first arrives; its spring only swings around the target after that.
        var fadeDuration: CFTimeInterval = 0.1215
        let stretchDuration: CFTimeInterval
        let widthBounce: CGFloat
        let heightBounce: CGFloat

        static func entry(_ stretch: Stretch) -> Springs {
            Springs(stretchDuration: 0.28, widthBounce: stretch.widthBounce, heightBounce: 0.32)
        }

        static let exit = Springs(stretchDuration: 0.45, widthBounce: 0.05, heightBounce: 0.05)
        /// After a pinch, whichever way it goes.
        static let release = Springs(
            alpha: Spring(duration: 0.28, bounce: 0.05), blur: Spring(duration: 0.28, bounce: 0.05),
            fadeDuration: 0.403, stretchDuration: 0.28, widthBounce: 0.32, heightBounce: 0.32)
    }

    private struct Fade {
        let alpha: CGFloat
        let blur: CGFloat
        let springs: Springs
        var start: CFTimeInterval?
    }

    private var blur: CGFloat = 0 {
        didSet { if Self.canBlur { setValue(blur, forKey: Self.blurRadius) } }
    }

    /// Spotlight's springs, except that an interrupted transition goes on from where it is.
    private func transition(from origin: [String: CGFloat]?, with springs: Springs, animated: Bool) {
        clock?.invalidate()
        fade = Fade(alpha: alphaValue, blur: blur, springs: springs)
        // AppKit ends its own window animations early whenever it takes the window for hidden.
        clock = animated ? (screen ?? .main)?.displayLink(target: self, selector: #selector(step)) : nil
        guard let clock else {
            surfaceView?.layer?.removeAnimation(forKey: Self.stretching)
            finishFade()
            return
        }
        stretchSurface(from: origin, with: springs)
        clock.add(to: .main, forMode: .common)
    }

    /// Counts from the first frame, so work that holds up the main thread cannot swallow the fade.
    @objc private func step(_ clock: CADisplayLink) {
        guard let fade else { return }
        let start = fade.start ?? clock.timestamp
        self.fade?.start = start
        let time = clock.targetTimestamp - start
        guard time < fade.springs.fadeDuration else {
            finishFade()
            return
        }
        alphaValue = fade.springs.alpha.value(
            fromValue: fade.alpha, toValue: isLeaving ? 0 : 1, initialVelocity: 0, time: time)
        blur = fade.springs.blur.value(
            fromValue: fade.blur, toValue: isLeaving ? Self.exitBlur : 0, initialVelocity: 0, time: time)
    }

    private func stopFade() {
        clock?.invalidate()
        clock = nil
        fade = nil
    }

    private func finishFade() {
        stopFade()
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
        guard let layer = surfaceView?.layer else { return nil }
        if let held { return stretched(layer, at: held.shown) }
        guard layer.animation(forKey: Self.stretching) != nil, let current = layer.presentation()
        else { return nil }
        return stretched(layer, at: 1).keys.reduce(into: [:]) { values, path in
            values[path] = current.value(forKeyPath: path) as? CGFloat
        }
    }

    /// View layers are anchored in a corner, so the center has to be moved back.
    private func stretched(_ layer: CALayer, at shown: CGFloat) -> [String: CGFloat] {
        let width = 1 + (stretch.width - 1) * (1 - shown)
        let height = 1 + (stretch.height - 1) * (1 - shown)
        return [
            "transform.scale.x": width,
            "transform.scale.y": height,
            "transform.translation.x": (1 - width) * layer.bounds.width / 2,
            "transform.translation.y": (1 - height) * layer.bounds.height / 2
        ]
    }

    /// An animation stopped in time, as AppKit owns the layer's own transform.
    private func holdStretch(at shown: CGFloat) {
        guard let layer = surfaceView?.layer else { return }
        let group = CAAnimationGroup()
        group.animations = stretched(layer, at: shown).map { path, value in
            let pose = CABasicAnimation(keyPath: path)
            pose.fromValue = value
            pose.toValue = value
            return pose
        }
        group.speed = 0
        layer.add(group, forKey: Self.stretching)
    }

    private func stretchSurface(from origin: [String: CGFloat]?, with springs: Springs) {
        guard let layer = surfaceView?.layer else { return }
        let start = origin ?? stretched(layer, at: isLeaving ? 1 : 0)
        let animations = stretched(layer, at: isLeaving ? 0 : 1).map { path, end in
            let spring = CASpringAnimation(
                perceptualDuration: springs.stretchDuration,
                bounce: path.hasSuffix("x") ? springs.widthBounce : springs.heightBounce)
            spring.keyPath = path
            spring.fromValue = start[path]
            spring.toValue = end
            return spring
        }
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = animations.map(\.duration).max() ?? 0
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
