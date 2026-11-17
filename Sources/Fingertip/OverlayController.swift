import AppKit
import QuartzCore

/// Transparent, click-through window covering one display, above everything
/// (menus, full-screen apps). It stays visible to full-screen capture.
final class OverlayWindow: NSWindow {
    init(screen: NSScreen) {
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.cursorWindow)))
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        setFrame(screen.frame, display: false)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// One overlay per display: tap effects behind and in front of the hand, all
/// inside a stage layer so a shake moves them together.
final class ScreenOverlay {
    let window: OverlayWindow
    let frame: CGRect
    let stage = CALayer()
    let fxBack = CALayer()
    let hand = CALayer()
    let fxFront = CALayer()

    init(screen: NSScreen, sprite: HandSprite) {
        window = OverlayWindow(screen: screen)
        frame = screen.frame

        // Layer-hosting view: we own the layer tree, AppKit doesn't touch it.
        let view = NSView(frame: CGRect(origin: .zero, size: frame.size))
        let root = CALayer()
        view.layer = root
        view.wantsLayer = true
        window.contentView = view

        stage.frame = root.bounds
        root.addSublayer(stage)
        for layer in [fxBack, fxFront] {
            layer.frame = stage.bounds
        }
        stage.addSublayer(fxBack)
        stage.addSublayer(hand)
        stage.addSublayer(fxFront)
        hand.isHidden = true
        apply(sprite)
    }

    func apply(_ sprite: HandSprite) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hand.contents = sprite.image
        hand.contentsScale = sprite.scale
        hand.bounds = CGRect(origin: .zero, size: sprite.size)
        hand.anchorPoint = sprite.anchor
        CATransaction.commit()
    }
}

/// Draws the hand that follows the cursor and plays the tap animation and effects.
final class OverlayController {
    private var overlays: [ScreenOverlay] = []
    private var sprite: HandSprite
    private var style: TapStyle
    private var timer: Timer?
    private var lastLocation = CGPoint(x: CGFloat.nan, y: CGFloat.nan)
    private var lastMoveTime: CFTimeInterval = 0
    private var recentClicks: [CFTimeInterval] = []
    private(set) var isVisible = false

    private var glove: Glove
    private var showArm: Bool

    init(intensity: Int, glove: Glove, showArm: Bool) {
        style = TapStyle.forLevel(intensity)
        self.glove = glove
        self.showArm = showArm
        sprite = HandRenderer.make(glove: glove, showArm: showArm, height: style.gloveHeight,
                                   scale: OverlayController.renderScale())
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.rebuildScreens() }
    }

    func setIntensity(_ level: Int) {
        style = TapStyle.forLevel(level)
        rerender()
    }

    func setAppearance(glove: Glove, showArm: Bool) {
        self.glove = glove
        self.showArm = showArm
        rerender()
    }

    /// Rebuilds the sprite even while hidden, so the next `show()` uses it.
    private func rerender() {
        sprite = HandRenderer.make(glove: glove, showArm: showArm, height: style.gloveHeight,
                                   scale: OverlayController.renderScale())
        overlays.forEach { $0.apply(sprite) }
    }

    func show() {
        guard !isVisible else { return }
        isVisible = true
        rebuildScreens()
        let t = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in self?.tick() }
        t.tolerance = 0
        RunLoop.main.add(t, forMode: .common)
        timer = t
        tick()
    }

    func hide() {
        guard isVisible else { return }
        isVisible = false
        timer?.invalidate()
        timer = nil
        overlays.forEach { $0.window.orderOut(nil) }
        overlays.removeAll()
    }

    // MARK: Tracking

    private func rebuildScreens() {
        overlays.forEach { $0.window.orderOut(nil) }
        overlays = NSScreen.screens.map { ScreenOverlay(screen: $0, sprite: sprite) }
        guard isVisible else { return }
        overlays.forEach { $0.window.orderFrontRegardless() }
        lastLocation = CGPoint(x: CGFloat.nan, y: CGFloat.nan)
        tick()
    }

    private func tick() {
        CursorHider.enforce()
        let loc = NSEvent.mouseLocation
        guard loc != lastLocation else { return }
        let now = CACurrentMediaTime()
        // Clamp the interval: a click calls tick() right after a timer tick, and a
        // sub-millisecond gap would make an ordinary move look like a flick.
        let previous = lastLocation, elapsed = max(now - lastMoveTime, 1.0 / 120)
        lastLocation = loc
        lastMoveTime = now

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for overlay in overlays {
            if NSMouseInRect(loc, overlay.frame, false) {
                overlay.hand.isHidden = false
                overlay.hand.position = CGPoint(x: loc.x - overlay.frame.minX, y: loc.y - overlay.frame.minY)
            } else if !overlay.hand.isHidden {
                overlay.hand.isHidden = true
            }
        }
        CATransaction.commit()

        if style.speedLines, !previous.x.isNaN, elapsed > 0 {
            addSpeedLines(from: previous, to: loc, elapsed: elapsed)
        }
    }

    /// Trails two short lines behind the hand when it moves faster than about 1.1 pt/ms.
    private func addSpeedLines(from previous: CGPoint, to loc: CGPoint, elapsed: CFTimeInterval) {
        let dx = loc.x - previous.x, dy = loc.y - previous.y
        let distance = hypot(dx, dy)
        let count = 2
        guard distance / CGFloat(elapsed) > 1100,
              let overlay = overlays.first(where: { NSMouseInRect(loc, $0.frame, false) }),
              TapEffects.liveLayerCount([overlay.fxBack, overlay.fxFront]) + count * TapEffects.speedLineLayers
                <= TapEffects.layerBudget else { return }
        let point = CGPoint(x: loc.x - overlay.frame.minX, y: loc.y - overlay.frame.minY)
        let direction = CGVector(dx: dx / distance, dy: dy / distance)
        for _ in 0..<count {
            TapEffects.speedLine(in: overlay.fxBack, at: point, direction: direction, scale: style.gloveHeight / 60)
        }
    }

    // MARK: Tapping

    /// Returns the click "energy" (0...1): rapid clicking makes taps livelier.
    @discardableResult
    func mouseDown() -> CGFloat {
        let now = CACurrentMediaTime()
        recentClicks = recentClicks.filter { now - $0 < 0.8 } + [now]
        let energy = min(1, CGFloat(recentClicks.count - 1) / 4)
        guard isVisible else { return energy }
        tick()

        let loc = NSEvent.mouseLocation
        guard let overlay = overlays.first(where: { NSMouseInRect(loc, $0.frame, false) }) else { return energy }

        let boost = 1 + 0.6 * energy
        let scale = 1 - min(0.5, style.press * boost)
        let tilt = -style.tilt * boost
        animate(overlay.hand, scale: scale, rotation: tilt, duration: 0.06)

        let point = CGPoint(x: loc.x - overlay.frame.minX, y: loc.y - overlay.frame.minY)
        let radius = style.star * (1 + 0.25 * energy)
        TapEffects.impactStar(in: overlay.fxBack, at: point, radius: radius)
        if style.focusLines > 0 {
            TapEffects.focusLines(in: overlay.fxBack, at: point, radius: radius, count: style.focusLines)
        }
        for _ in 0..<style.sparkles {
            TapEffects.sparkle(in: overlay.fxFront, at: point, radius: radius)
        }
        if style.wordScale > 0 {
            TapEffects.word(in: overlay.fxFront, at: point, scale: style.wordScale)
        }
        if style.shake > 0 {
            TapEffects.shake(overlay.stage, amplitude: style.shake)
        }
        return energy
    }

    func mouseUp() {
        guard isVisible else { return }
        for overlay in overlays {
            spring(overlay.hand, keyPath: "transform.scale", to: 1)
            spring(overlay.hand, keyPath: "transform.rotation.z", to: 0)
        }
    }

    private func animate(_ layer: CALayer, scale: CGFloat, rotation: CGFloat, duration: CFTimeInterval) {
        for (keyPath, value) in [("transform.scale", scale), ("transform.rotation.z", rotation)] {
            let anim = CABasicAnimation(keyPath: keyPath)
            anim.fromValue = layer.presentation()?.value(forKeyPath: keyPath) ?? layer.value(forKeyPath: keyPath)
            anim.toValue = value
            anim.duration = duration
            anim.timingFunction = CAMediaTimingFunction(name: .easeOut)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.setValue(value, forKeyPath: keyPath)
            CATransaction.commit()
            layer.add(anim, forKey: keyPath)
        }
    }

    private func spring(_ layer: CALayer, keyPath: String, to value: CGFloat) {
        let anim = CASpringAnimation(keyPath: keyPath)
        anim.fromValue = layer.presentation()?.value(forKeyPath: keyPath) ?? layer.value(forKeyPath: keyPath)
        anim.toValue = value
        anim.mass = 1
        anim.stiffness = 700
        anim.damping = style.damping
        anim.duration = anim.settlingDuration
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.setValue(value, forKeyPath: keyPath)
        CATransaction.commit()
        layer.add(anim, forKey: keyPath)
    }

    private static func renderScale() -> CGFloat {
        NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
    }
}
