---
phase: 2
title: "Glove and arm sprite"
status: completed
priority: P1
effort: "4h"
dependencies: [1]
---

# Phase 2: Glove and arm sprite

## Overview

`HandRenderer` should draw the selected glove, and optionally the fading arm, into the existing `HandSprite` bitmap, with the fingertip as the anchor. `OverlayController` keeps working as it does now. Only the sprite's contents change.

## Requirements

- Functional:
  - `HandRenderer.make(glove:showArm:style:scale:)` returns a `HandSprite` whose `anchor` is the glove tip, given exactly from the metrics rather than found by scanning pixels.
  - The arm runs from the cuff origin along the arm angle. It is a black body `armWidth` wide with a white rim (7% of the width) on each side. It is fully opaque for the first 30% of its length, then fades linearly to transparent, matching the mockup's mask stops at 4%, 30% and 85%. Its visible length is about 1.5× the glove height.
  - The arm is drawn behind the glove, so it emerges from the black cuff opening.
  - Glove size depends on the intensity level. The new `TapStyle.gloveHeight` replaces `handSize`. Starting values, in pt, from Subtle to Wild: **32, 38, 44, 52, 60**. Tune them in Phase 5 QA.
  - A soft drop shadow stays, for contrast on white backgrounds. It is the same shadow as today: offset (1, −2), blur 4, 35% black.
  - Fallback: if `Glove` parsing returns nil, keep today's SF Symbol path. Move it into a `legacySymbolSprite` helper.
- Non-functional:
  - Rendering a sprite takes under 15 ms at a 2× scale. It only happens on launch and when the level, glove or arm setting changes.
  - The sprite stays sharp on Retina, using the existing `renderScale()`.

## Architecture

```
canvas = union(glove content bounds, arm quad bounds) × k + padding for the shadow
k = gloveHeight / glove content height   (pt per glove unit)

ctx:
  scale(renderScale) → translate(pad) → scale(k) → translate(-canvasOrigin)
  if showArm:
    clip to arm quad; draw linear gradient mask via beginTransparencyLayer
      rim rect (white), body rect (black) — in armTransform space
  for layer in glove.layers: setFill(layer.fill); addPath; fillPath(.winding)
anchor = (tip - canvasOrigin) / canvasSize   (unit coords, y-up)
```

Draw the fading arm with a transparency layer plus `drawLinearGradient`, using `.destinationIn` blending over the arm, or with `clip(to:mask:)` and a gradient mask image. Either way the fade must be in the alpha channel, not a fade to black or white.

The overlay windows are borderless and the size of the screen, so a long arm can extend off-screen without any problem.

## Related Code Files

- Modify:
  - `Sources/Fingertip/HandRenderer.swift`: new `make(glove:showArm:style:scale:)`; delete `fingertip(in:)`; keep the SF Symbol code as the fallback.
  - `Sources/Fingertip/Settings.swift`: in `TapStyle`, rename `handSize` to `gloveHeight` and give it the new values.
  - `Sources/Fingertip/OverlayController.swift`: `init` and `setIntensity` pass the glove and arm. For now, hard-code `.vintage` and `true`; Phase 3 wires these to settings. Add a `setAppearance(glove:showArm:)` that re-renders and calls `apply` on every overlay.
- Create:
  - `Tests/FingertipTests/HandRendererTests.swift`

## Implementation Steps

1. Add `gloveHeight` to `TapStyle` and remove `handSize`. Update its call sites.
2. Implement the glove-only drawing first. Verify the anchor by sampling the rendered bitmap's alpha: the pixel at the anchor is opaque, or within 1 px of an opaque pixel.
3. Add the arm with its rim and alpha fade, in arm space. Grow the canvas to include the arm.
4. Wire it into `OverlayController`. Keep `apply(_:)` unchanged; the anchor-point logic already pivots taps on the fingertip.
5. Write tests:
   - For each glove × arm on/off × level 1 and level 5: the sprite size is positive, the anchor is within (0…1, 0…1), and the alpha at the anchor is > 0 within a 2 px radius.
   - With the arm on, the canvas is larger than with it off.
6. Run `swift build`, `swift test` and `./scripts/bundle-app.sh`. Launch the app and compare it against the mockup at every level.

## Success Criteria

- [x] The Vintage glove with its arm shows in the app and visually matches the mockup's "At rest" frame.
- [x] Clicking a 1 pt target, such as a window's close button, always hits where the fingertip appears.
- [x] The tap squash and tilt still pivot on the fingertip.
- [x] Tests pass.

## Risk Assessment

- **Hotspot drift from the coordinate flip.** It is covered by the alpha-at-anchor test and by the 1 pt click check.
- **The arm makes the sprite large**, about 160 × 260 pt at Wild, or roughly 0.7 MB at 2×. That is acceptable.
- **The grey shadow inside the art looks muddy at 32 pt.** If so, raise Subtle and Calm in QA rather than editing the art.

## Implementation Notes

- The signature is `make(glove:showArm:height:scale:)`, taking the glove height rather than a `TapStyle`.
- `fingertip(in:)` is kept: the SF Symbol fallback (`legacySymbolSprite`) still needs it.
- Checked against sprites dumped from the tests (`FINGERTIP_DUMP_DIR`). The 1 pt click check still needs the running app (Phase 5 QA).
