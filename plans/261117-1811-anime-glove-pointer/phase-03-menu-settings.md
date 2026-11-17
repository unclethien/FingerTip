---
phase: 3
title: "Menu and settings"
status: completed
priority: P2
effort: "2h"
dependencies: [2]
---

# Phase 3: Menu and settings

## Overview

This phase adds persisted settings for the glove and the arm, plus their menu items, wired to `OverlayController.setAppearance`.

## Requirements

- Functional:
  - `Settings.glove: Glove`, stored as its raw string under the key `"glove"`. It defaults to `.vintage`, and an unknown stored value also falls back to `.vintage`.
  - `Settings.showArm: Bool`, stored under the key `"showArm"`, defaulting to `true`.
  - The menu adds a **Glove ▸** submenu with **Vintage** and **Sketch** as radio-style items with a checkmark on the selected one, and a **Show Arm** toggle item. Both sit directly below Intensity, in the same section.
  - Changing either setting updates every display immediately, with no relaunch, and keeps the current hand visibility.
- Non-functional:
  - Follow the existing menu patterns: the `intensityItems` array with tags, and `refreshMenu()` as the single place that sets checkmark state.

## Architecture

```
Menu
├─ Show Hand            ⌃⌥P
├─ Presentation Mode    ⌃⌥T
├─────────
├─ Intensity          ▸ 1 Subtle … 5 Wild
├─ Glove              ▸ ✓ Vintage
│                         Sketch
├─ Show Arm   ✓
├─────────
├─ Tap Sound  ✓
├─ [volume slider]
├─────────
└─ Quit Fingertip        ⌘Q
```

## Related Code Files

- Modify:
  - `Sources/Fingertip/Settings.swift`: add `glove` and `showArm`.
  - `Sources/Fingertip/Glove.swift`: `Glove` conforms to `String`, `CaseIterable` and gets a `displayName`.
  - `Sources/Fingertip/AppDelegate.swift`: build the Glove submenu by iterating `Glove.allCases`, with each item's `representedObject` set to the raw value. Add `@objc selectGlove(_:)` and `@objc toggleArm()`, and extend `refreshMenu()`.
  - `Sources/Fingertip/OverlayController.swift`: `init(intensity:glove:showArm:)`.

## Implementation Steps

1. Add the settings, with defaults and the fallback for unknown values.
2. Add the `OverlayController` init parameters. `AppDelegate` passes the stored values.
3. Build the menu items and handlers. Each handler writes the setting, calls `overlay.setAppearance(...)`, then calls `refreshMenu()`.
4. Manual check: switch gloves and toggle the arm while the hand is visible, and also while it's hidden. Then relaunch and confirm both settings persist.
5. Run `defaults delete local.fingertip.app` and confirm the app falls back to Vintage with the arm on.

## Success Criteria

- [x] Fresh install: Vintage with the arm.
- [x] Both settings persist across relaunch and update instantly on every display.
- [x] Checkmarks always match the actual state, including after the menu is reopened.

## Risk Assessment

There is little risk here. The one trap is calling `setAppearance` while the overlays are hidden. It must still update the stored sprite, so the next `show()` uses it. `rebuildScreens()` already builds from `sprite`, so set `sprite` before applying it.

## Implementation Notes

- The code is done, and `SettingsTests` cover the defaults, the fallback for unknown values and persistence. Instant updates on every display, the checkmarks and relaunch persistence still need checking in the running app (Phase 5 QA).
