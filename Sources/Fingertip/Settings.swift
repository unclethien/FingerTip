import Foundation

/// Persisted user preferences. Presentation mode is deliberately not persisted,
/// so a relaunch never starts with clicks blocked.
final class Settings {
    static let shared = Settings()
    private let defaults = UserDefaults.standard

    var handEnabled: Bool {
        get { defaults.object(forKey: "handEnabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "handEnabled") }
    }

    /// 1 (subtle) ... 5 (wild)
    var intensity: Int {
        get { min(5, max(1, defaults.object(forKey: "intensity") as? Int ?? 3)) }
        set { defaults.set(min(5, max(1, newValue)), forKey: "intensity") }
    }

    var soundEnabled: Bool {
        get { defaults.object(forKey: "soundEnabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "soundEnabled") }
    }

    /// 0...1
    var volume: Float {
        get { defaults.object(forKey: "volume") as? Float ?? 0.6 }
        set { defaults.set(min(1, max(0, newValue)), forKey: "volume") }
    }

    var glove: Glove {
        get { (defaults.string(forKey: "glove")).flatMap(Glove.init(rawValue:)) ?? .default }
        set { defaults.set(newValue.rawValue, forKey: "glove") }
    }

    var showArm: Bool {
        get { defaults.object(forKey: "showArm") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "showArm") }
    }
}

/// Visual parameters for each intensity level. Effect values match the
/// anime pointer mockup the look was designed in.
struct TapStyle {
    let name: String
    let gloveHeight: CGFloat   // glove height in points, arm excluded
    let press: CGFloat         // how far the hand squashes on press (scale delta)
    let tilt: CGFloat          // radians of knock tilt on press
    let damping: CGFloat       // spring damping on release (lower = bouncier)
    let star: CGFloat          // impact star radius in points
    let focusLines: Int        // radial focus lines around the impact (0 = none)
    let sparkles: Int
    let wordScale: CGFloat     // size of the "ツン!" word (0 = none)
    let shake: CGFloat         // shake amplitude in points (0 = none)
    let speedLines: Bool       // trail lines behind fast movement

    static let levels: [TapStyle] = [
        TapStyle(name: "Subtle", gloveHeight: 32, press: 0.06, tilt: 0.00, damping: 30,
                 star: 11, focusLines: 0, sparkles: 0, wordScale: 0, shake: 0, speedLines: false),
        TapStyle(name: "Calm", gloveHeight: 38, press: 0.12, tilt: 0.05, damping: 22,
                 star: 14, focusLines: 8, sparkles: 1, wordScale: 0, shake: 0, speedLines: false),
        TapStyle(name: "Lively", gloveHeight: 44, press: 0.18, tilt: 0.12, damping: 15,
                 star: 17, focusLines: 12, sparkles: 2, wordScale: 0, shake: 0, speedLines: true),
        TapStyle(name: "Bold", gloveHeight: 52, press: 0.24, tilt: 0.20, damping: 11,
                 star: 21, focusLines: 16, sparkles: 3, wordScale: 0.95, shake: 0, speedLines: true),
        TapStyle(name: "Wild", gloveHeight: 60, press: 0.32, tilt: 0.30, damping: 8,
                 star: 26, focusLines: 22, sparkles: 4, wordScale: 1.1, shake: 4, speedLines: true),
    ]

    static func forLevel(_ level: Int) -> TapStyle { levels[min(5, max(1, level)) - 1] }
}
