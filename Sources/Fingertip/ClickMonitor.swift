import AppKit
import ApplicationServices

/// Observes clicks system-wide.
///
/// Normal mode uses a passive global monitor (no permission needed): clicks go
/// through to apps as usual. Presentation mode installs an event tap that
/// swallows mouse buttons so clicks only animate the hand; this requires the
/// Accessibility permission. Clicks on the menu bar still pass through so the
/// menu stays reachable.
final class ClickMonitor {
    var onDown: (() -> Void)?
    var onUp: (() -> Void)?

    private var globalMonitor: Any?
    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    private(set) var isBlocking = false

    func start() {
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown,
                                           .leftMouseUp, .rightMouseUp, .otherMouseUp]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            guard let self, !self.isBlocking else { return }
            self.dispatch(isDown: [.leftMouseDown, .rightMouseDown, .otherMouseDown].contains(event.type))
        }
    }

    static func hasAccessibility(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }

    /// Returns false when the tap couldn't be created (missing permission).
    @discardableResult
    func setBlocking(_ block: Bool) -> Bool {
        if !block {
            removeTap()
            isBlocking = false
            return true
        }
        guard tap == nil else { isBlocking = true; return true }
        guard ClickMonitor.hasAccessibility(prompt: true) else { return false }

        let types: [CGEventType] = [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
                                    .otherMouseDown, .otherMouseUp, .leftMouseDragged,
                                    .rightMouseDragged, .otherMouseDragged]
        let mask = types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            let monitor = Unmanaged<ClickMonitor>.fromOpaque(refcon!).takeUnretainedValue()
            return monitor.handleTap(type: type, event: event)
        }
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                           options: .defaultTap, eventsOfInterest: mask,
                                           callback: callback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            return false
        }
        tap = port
        tapSource = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), tapSource, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        isBlocking = true
        return true
    }

    private func removeTap() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        tap = nil
        tapSource = nil
    }

    private func handleTap(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        if isOverMenuBar() { return Unmanaged.passUnretained(event) }

        switch type {
        case .leftMouseDown, .rightMouseDown, .otherMouseDown: dispatch(isDown: true)
        case .leftMouseUp, .rightMouseUp, .otherMouseUp: dispatch(isDown: false)
        default: break
        }
        return nil // swallow: the click never reaches the app underneath
    }

    private func isOverMenuBar() -> Bool {
        let loc = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(loc, $0.frame, false) }) else { return false }
        let menuBarHeight = screen.frame.maxY - screen.visibleFrame.maxY
        return loc.y >= screen.frame.maxY - max(menuBarHeight, NSStatusBar.system.thickness)
    }

    private func dispatch(isDown: Bool) {
        if isDown { onDown?() } else { onUp?() }
    }
}
