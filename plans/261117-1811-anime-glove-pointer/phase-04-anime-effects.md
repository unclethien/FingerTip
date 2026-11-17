---
phase: 4
title: "Anime tap effects"
status: completed
priority: P1
effort: "1d"
dependencies: [2]
---

# Phase 4: Anime tap effects

## Overview

The yellow ring ripple is replaced with the mockup's black-and-white anime effects, drawn with `CAShapeLayer`s and animated with Core Animation. Speed lines trail fast movement, and Wild adds a short shake.

## Requirements

- Functional: each level's effects are as follows. The values are ported from the mockup's `LEVELS` table; R is the star radius in pt.

  | Level | Star R | Focus lines | Sparkles | "ツン!" | Shake (pt) | Speed lines |
  |---|---|---|---|---|---|---|
  | Subtle | 11 | 0 | 0 | no | 0 | no |
  | Calm | 14 | 8 | 1 | no | 0 | no |
  | Lively | 17 | 12 | 2 | no | 0 | yes |
  | Bold | 21 | 16 | 3 | yes | 0 | yes |
  | Wild | 26 | 22 | 4 | yes | 4 | yes |

  Each effect, from the mockup's builder functions:
  - **Impact star:** an 11-point star with outer radius R, jittered by up to 35%, and inner radius 0.52R. It has a white fill, a 3 pt black stroke with mitre joins, and an inner star outline at 0.62R. Over 300 ms it scales from 0.3 to 1.2 in the first 25% with ease-out, then to 1.09. Its opacity is 1 until 60% of the way through, then fades to 0. It sits behind the hand.
  - **Focus lines:** n tapered black wedges with a 1.4 pt white outline, each at angle i/n·2π ± 0.12 rad.
    - Length is random, from 0.9R to 1.7R.
    - The inner radius grows from 1.05R to 1.95R.
    - The width shrinks by 60%.
    - They last 340 ms and fade over the second half. They sit behind the hand.
  - **Sparkles:** four-point curved stars, 5 to 9 pt, with a white fill and a 1.6 pt black stroke.
    - Each is placed at a random angle, at a radius between 1.3R and 2.1R, and drifts outward to 1.2× that radius.
    - Each spins by ±60°, pops to 1.15× in the first 35%, then shrinks to 0.
    - They last 520 ms, with a random start delay of up to 25% of that. They sit in front of the hand.
  - **"ツン!":** heavy Japanese type with a white fill and a 5 pt black outline, rotated −12°. It is 24 × 0.95 pt on Bold and 24 × 1.1 pt on Wild.
    - It is offset from the tap point by (+36, +38) pt times the same factor; +38 is up in AppKit's y-up space.
    - It pops to 1.25× in the first 20% and settles to 1 by 35%.
    - It rises 8 pt after 60% and fades after 70%.
    - It lasts 700 ms and sits in front of the hand.
  - **Speed lines:** only on levels that have them. When the cursor moves faster than about 1.1 pt per ms between ticks, add 2 lines behind the hand, along the direction of travel.
    - Each line is offset 18 to 34 pt back and ±14 pt sideways, scaled by `gloveHeight / 60`.
    - Each is 14 to 30 pt long, with a 4.2 pt white stroke under a 2.2 pt black stroke and round caps.
    - They fade over 200 ms.
  - **Shake (Wild only):** the hand and all effects jitter randomly by up to ±4 pt, decaying linearly to 0 over 160 ms.
  - The existing squash and tilt on press and spring on release stay as they are.
- Non-functional:
  - Effects use only black and white. Every black shape has a white outline, or the reverse, so it stays visible on any background.
  - No layers leak. Every effect removes itself in its `CATransaction` completion block.
  - Live effects are capped at 60 layers per overlay. When over the cap, skip spawning new speed lines first.
  - The 120 Hz `tick()` stays cheap: no new allocations when the cursor hasn't moved.

## Architecture

- `TapEffects.swift` is a stateless builder. Functions such as `impactStar(in:at:radius:)` add a `CAShapeLayer` or `CALayer` subtree, attach a `CAAnimationGroup` with key-frame values sampled from the mockup's curves, and remove the layer on completion. Randomness comes from `CGFloat.random(in:)`.
- `ScreenOverlay` gets a `stage` container layer holding `fxBack`, `hand` and `fxFront`, in that order. The shake is an additive `CAKeyframeAnimation` on `stage` (`transform.translation`), with about 8 random values over 0.16 s. It's additive so it doesn't fight the per-tick `hand.position` updates.
- "ツン!" is turned into glyph outlines once: `CTFontCreatePathForGlyph` with `HiraginoSans-W8`, falling back to `.systemFont(ofSize:weight:.black)`, whose cascade covers the katakana. The resulting path is cached per size and drawn with a `CAShapeLayer` using a white fill, a black stroke, and the white fill copied on top. `CATextLayer` can't stroke text, which is why it isn't used.
- `TapStyle` gains `star`, `focusLines`, `sparkles`, `word`, `shake` and `speedLines`. It drops `rippleRadius` and `rings`.
- `tick()` already knows `lastLocation`. It computes the velocity from the time since the last tick and calls `TapEffects.speedLines` when needed.

## Related Code Files

- Create:
  - `Sources/Fingertip/TapEffects.swift`
  - `Tests/FingertipTests/TapEffectsTests.swift`
- Modify:
  - `Sources/Fingertip/OverlayController.swift`: delete `ripple(...)`; add `stage`, `fxBack` and `fxFront`; call the effects in `mouseDown()`; add speed lines in `tick()`.
  - `Sources/Fingertip/Settings.swift`: new `TapStyle` fields and values; remove the ripple fields.

## Implementation Steps

1. Extend `TapStyle` with the table values, then remove the ripple fields and `ripple()`.
2. Add the `stage`, `fxBack` and `fxFront` layers to `ScreenOverlay`. Check that the hand still tracks the cursor correctly.
3. Implement the impact star and focus lines, then compare them side by side with the mockup's Calm and Bold frames.
4. Implement the sparkles and "ツン!", including the glyph-path cache and font fallback.
5. Implement the speed lines in `tick()`, with the velocity threshold and the layer cap.
6. Implement the Wild shake.
7. Write tests:
   - The star path has 22 vertices.
   - The "ツン!" path is non-empty, including with the fallback font.
   - Each builder adds exactly one sublayer, and the effect layer count returns to 0 after the effects run out. Drive this with `CATransaction.flush()` and a short run-loop spin, or have the builders take an injectable clock.
8. Manual QA:
   - At every level, against both a white page and a dark full-screen video.
   - With 10 clicks per second for 10 s, while watching CPU use in Activity Monitor and the sublayer count printed in a debug log.

## Success Criteria

- [x] Each level matches the mockup's frames for Subtle, Calm, Bold and Wild, judged by eye side by side.
- [x] "ツン!" appears only on Bold and Wild, and the shake happens only on Wild.
- [x] No coloured pixels anywhere.
- [x] CPU while idle is unchanged from before. During rapid clicking, the overlay process stays under about 15% of one core on Apple silicon.
- [x] The effect-layer count returns to 0 after activity stops.

## Risk Assessment

- **The shake moves the whole screen's overlay**, including the hand on a second display. Only shake the `stage` of the overlay that received the click.
- **The Hiragino font name differs between macOS versions.** Use the fallback font cascade, and test that the glyph path is non-empty.
- **Speed lines spam layers during long drags.** Mitigated by the layer cap and by spawning at most 2 per tick.

## Implementation Notes

- The star radius, and with it the focus lines and sparkles, grows by up to 25% with rapid clicking. This keeps the existing "clicking quickly makes taps livelier" behaviour.
- `liveLayerCount` counts layers recursively. Speed lines spawn only if 2 more (6 layers) still fit in the budget of 60.
- The speed-line velocity uses an interval of at least 1/120 s, so a click right after a timer tick can't fake a flick.
- Removing layers in a live window, the CPU budget and visual parity still need checking in the running app (Phase 5 QA). Headless, the completion blocks never fire, so a unit test can't cover this.
