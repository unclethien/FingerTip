import CoreGraphics
import Foundation
import Testing
@testable import Fingertip

/// Settings read and write `UserDefaults.standard`. Under `swift test` that is the test host's own domain,
/// not `local.fingertip.app`, and each test clears the keys it touches before and after running.
@Suite(.serialized)
struct SettingsTests {
    private static let keys = ["glove", "showArm", "intensity"]

    private func withCleanDefaults(_ body: () -> Void) {
        let defaults = UserDefaults.standard
        Self.keys.forEach { defaults.removeObject(forKey: $0) }
        defer { Self.keys.forEach { defaults.removeObject(forKey: $0) } }
        body()
    }

    @Test func freshSettingsUseVintageWithArmAndLevelThree() {
        withCleanDefaults {
            #expect(Settings.shared.glove == .vintage)
            #expect(Settings.shared.showArm == true)
            #expect(Settings.shared.intensity == 3)
        }
    }

    @Test func unknownStoredGloveFallsBackToVintage() {
        withCleanDefaults {
            UserDefaults.standard.set("chrome", forKey: "glove")
            #expect(Settings.shared.glove == .vintage)
        }
    }

    @Test func gloveAndArmPersistThroughUserDefaults() {
        withCleanDefaults {
            Settings.shared.glove = .sketch
            Settings.shared.showArm = false
            #expect(UserDefaults.standard.string(forKey: "glove") == "sketch")
            #expect(Settings.shared.glove == .sketch)
            #expect(Settings.shared.showArm == false)
        }
    }

    @Test func intensityIsClampedToTheFiveLevels() {
        withCleanDefaults {
            Settings.shared.intensity = 9
            #expect(Settings.shared.intensity == 5)
            Settings.shared.intensity = 0
            #expect(Settings.shared.intensity == 1)
        }
    }
}

struct TapStyleTableTests {
    /// Values from the mockup's LEVELS table and the plan's effects table.
    /// Columns: name, glove height, star radius, focus lines, sparkles, word scale, shake, speed lines.
    static let expected: [(String, CGFloat, CGFloat, Int, Int, CGFloat, CGFloat, Bool)] = [
        ("Subtle", 32, 11, 0, 0, 0, 0, false),
        ("Calm", 38, 14, 8, 1, 0, 0, false),
        ("Lively", 44, 17, 12, 2, 0, 0, true),
        ("Bold", 52, 21, 16, 3, 0.95, 0, true),
        ("Wild", 60, 26, 22, 4, 1.1, 4, true),
    ]

    @Test func levelTableMatchesTheMockup() {
        #expect(TapStyle.levels.count == Self.expected.count)
        for (style, row) in zip(TapStyle.levels, Self.expected) {
            #expect(style.name == row.0, "name for \(row.0)")
            #expect(style.gloveHeight == row.1, "gloveHeight for \(row.0)")
            #expect(style.star == row.2, "star for \(row.0)")
            #expect(style.focusLines == row.3, "focusLines for \(row.0)")
            #expect(style.sparkles == row.4, "sparkles for \(row.0)")
            #expect(style.wordScale == row.5, "wordScale for \(row.0)")
            #expect(style.shake == row.6, "shake for \(row.0)")
            #expect(style.speedLines == row.7, "speedLines for \(row.0)")
        }
    }

    @Test func forLevelClampsOutOfRangeValues() {
        #expect(TapStyle.forLevel(0).name == "Subtle")
        #expect(TapStyle.forLevel(-3).name == "Subtle")
        #expect(TapStyle.forLevel(9).name == "Wild")
        #expect(TapStyle.forLevel(4).name == "Bold")
    }

    @Test func wordAppearsOnlyOnBoldAndWildAndShakeOnlyOnWild() {
        for level in 1...5 {
            let style = TapStyle.forLevel(level)
            #expect((style.wordScale > 0) == (level >= 4), "word on level \(level)")
            #expect((style.shake > 0) == (level == 5), "shake on level \(level)")
        }
    }
}
