import AppKit

/// Hides the system cursor while the hand is shown.
///
/// `CGDisplayHideCursor` normally only works while the calling app is frontmost.
/// The private WindowServer connection property "SetsCursorInBackground" lifts
/// that restriction. Other apps' own cursor hide/unhide calls (e.g. text views
/// hiding the cursor while typing) can make it visible again, so the overlay's
/// frame loop calls `enforce()` to re-hide it whenever WindowServer reports it
/// visible. If the private symbols are unavailable, the hand still works on top
/// of the visible system cursor.
enum CursorHider {
    private typealias ConnectionFn = @convention(c) () -> Int32
    private typealias SetPropertyFn = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
    private typealias IsVisibleFn = @convention(c) (Int32) -> Bool

    private static let rtld = UnsafeMutableRawPointer(bitPattern: -2)
    private static var wantsHidden = false

    private static let connection: Int32? = {
        guard let sym = dlsym(rtld, "SLSMainConnectionID") ?? dlsym(rtld, "_CGSDefaultConnection") else { return nil }
        return unsafeBitCast(sym, to: ConnectionFn.self)()
    }()

    private static let isVisibleFn: IsVisibleFn? = {
        guard let sym = dlsym(rtld, "SLSCursorIsVisible") ?? dlsym(rtld, "CGSCursorIsVisible") else { return nil }
        return unsafeBitCast(sym, to: IsVisibleFn.self)
    }()

    private static let backgroundControl: Bool = {
        guard let connection,
              let sym = dlsym(rtld, "SLSSetConnectionProperty") ?? dlsym(rtld, "CGSSetConnectionProperty") else { return false }
        let set = unsafeBitCast(sym, to: SetPropertyFn.self)
        return set(connection, connection, "SetsCursorInBackground" as CFString, kCFBooleanTrue) == 0
    }()

    /// nil when visibility can't be queried.
    private static func isVisible() -> Bool? {
        guard let connection, let isVisibleFn else { return nil }
        return isVisibleFn(connection)
    }

    static func setHidden(_ shouldHide: Bool) {
        _ = backgroundControl
        wantsHidden = shouldHide
        if shouldHide {
            enforce()
        } else {
            // Undo every hide we issued: show until WindowServer reports visible.
            hiddenBlindly = false
            var attempts = 0
            repeat {
                CGDisplayShowCursor(CGMainDisplayID())
                attempts += 1
            } while isVisible() == false && attempts < 64
        }
    }

    /// Re-hides the cursor if something made it visible again. Cheap enough to
    /// call every frame.
    static func enforce() {
        guard wantsHidden else { return }
        switch isVisible() {
        case .some(false): return
        case .some(true): CGDisplayHideCursor(CGMainDisplayID())
        case .none:
            // Can't query visibility: hide once and don't stack further hides.
            if !hiddenBlindly {
                CGDisplayHideCursor(CGMainDisplayID())
                hiddenBlindly = true
            }
        }
    }

    private static var hiddenBlindly = false
}
