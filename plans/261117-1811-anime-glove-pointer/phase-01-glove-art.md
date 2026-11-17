---
phase: 1
title: "Glove art and path parser"
status: completed
priority: P1
effort: "4h"
dependencies: []
---

# Phase 1: Glove art and path parser

## Overview

This phase brings both glove SVGs into the repo, embeds them in the binary, and turns them into filled `CGPath` layers along with each glove's hotspot and cuff metrics. It also adds the project's first test target.

## Requirements

- Functional:
  - Both gloves load at runtime without a resource bundle.
  - Each glove exposes:
    - its colour layers, in paint order, each with a fill colour and a `CGPath`;
    - its content bounds;
    - its fingertip hotspot;
    - its arm frame (origin, angle and width).
- Non-functional:
  - Parsing both gloves takes under 5 ms in a release build.
  - Parsing must never crash on malformed data. A parse failure returns nil, and the app then falls back to the SF Symbol hand that exists today.

## Architecture

**Why embedded strings, not resources.** SwiftPM resources need `Bundle.module`. Its generated accessor looks for `Fingertip_Fingertip.bundle` next to the `.app`, or in the `.build` folder. `scripts/bundle-app.sh` only copies the binary. A resource bundle at the root of the `.app` also breaks the code seal. Embedding about 22 KB of SVG text as Swift string literals avoids all of that.

**SVG subset.** Both files are potrace output with a fixed shape:
- one `<svg viewBox>`;
- one `<g transform="translate(0,1024) scale(0.1,-0.1)" fill="#rrggbb">` per colour layer;
- `<path d="…">` children that use only the commands `M m c l z`.

The parser therefore supports only:
- the `viewBox` attribute;
- a group's `translate(...) scale(...)` transform;
- a group's `fill`;
- the path commands `M/m L/l C/c Z/z`.

Anything else is rejected with nil. A general SVG parser is not a goal.

Potrace encodes holes as reverse-wound subpaths, so layers must be filled with the **non-zero winding** rule, which is `CGContext.fillPath(using: .winding)`.

**Metrics.** These values are hand-measured in glove units, the same units as the mockup's `GLOVES` entries:

| Glove | viewBox | Tip | Arm origin | Arm angle | Arm width |
|---|---|---|---|---|---|
| Vintage (I) | `0 0 1024 1024`, content about `64 59 898 914` | (108, 76) | (800, 815) | −38° | 230 |
| Sketch (F) | `190 175 670 680` | (228, 202) | (740, 751) | −40° | 160 |

These coordinates use the SVG convention: y points down and the angle is clockwise from +y. Convert them once, inside the loader, to the bottom-left-origin space used by `CGContext`, so no other code has to think about flipping.

## Related Code Files

- Create:
  - `assets/gloves/vintage.svg`, copied from `plans/261117-1811-anime-glove-pointer/assets/glove-vintage.svg`
  - `assets/gloves/sketch.svg`, copied from `plans/261117-1811-anime-glove-pointer/assets/glove-sketch.svg`
  - `scripts/embed-gloves.sh`, which regenerates `GloveArt.generated.swift` from `assets/gloves/*.svg`
  - `Sources/Fingertip/GloveArt.generated.swift`, generated and committed; its header says "do not edit"
  - `Sources/Fingertip/Glove.swift`, containing:
    - the `Glove` enum (`vintage`, `sketch`), with its display name, metrics and lazy parsed layers;
    - `GloveLayer`, which pairs a `fill: CGColor` with a `path: CGPath`.
  - `Sources/Fingertip/SVGPath.swift`, the minimal parser described above
  - `Tests/FingertipTests/SVGPathTests.swift`, using Swift Testing
- Modify:
  - `Package.swift`: add `.testTarget(name: "FingertipTests", dependencies: ["Fingertip"], path: "Tests/FingertipTests")`. SwiftPM lets tests `@testable import` an executable target on macOS.

## Implementation Steps

1. Copy both SVGs into `assets/gloves/`, then re-open them in a browser to confirm they render.
2. Write `scripts/embed-gloves.sh`. For each SVG it emits `static let <name> = #"""<file contents>"""#` inside `enum GloveArt`, using `set -euo pipefail`. Run it and commit the output.
3. Implement `SVGPath.parse(_ svg: String) -> (viewBox: CGRect, layers: [(fill: CGColor, path: CGPath)])?`:
   - Read the attributes with simple regex or scanner extraction, not `XMLParser`. The files are machine-written and regular.
   - Tokenize the `d` data into commands and numbers. Handle implicit command repetition, which potrace relies on: after `c`, numbers keep coming in groups of six.
   - Apply the group transform to every point while building the `CGMutablePath`.
4. Implement `Glove`:
   - Hold the static metrics from the table.
   - Parse lazily on first access and cache the result. Everything runs on the main thread, so no locking is needed.
   - Provide a `tipInContent` point and an `armTransform: CGAffineTransform`, both already converted to y-up.
5. Add tests:
   - Both gloves parse to the expected number of layers: 4 for Vintage, 3 for Sketch.
   - Each layer's bounding box falls inside the viewBox.
   - The tip lies on or within 12 units of the union of the opaque layers.
   - A malformed string returns nil.
   - `M 0 0 c 1 1 2 2 3 3 4 4 5 5 6 6 z` produces two curves, which proves implicit repetition works.
6. Run `swift build` and `swift test`.

## Success Criteria

- [x] `swift test` passes, and the tests cover both gloves, malformed input and implicit command repetition.
- [x] `GloveArt.generated.swift` regenerates byte-for-byte from `scripts/embed-gloves.sh`.
- [x] The app still builds and behaves exactly as before. Nothing uses the new code yet.

## Risk Assessment

- **Swift Testing is unavailable on a machine with only the Command Line Tools.** It was verified present: CLT 6.4.2 ships `Testing.framework`. If CI lacks it, run `swift build` only and record that.
- **Large string literals slow compile times.** About 22 KB is fine. If it isn't, split the literal per layer.
- **A wrong winding rule fills holes solid.** The tests cover it, by checking that a point inside the Vintage cuff opening falls in the black layer and not the white one.

## Implementation Notes

- Glove metrics stay in SVG space (y down). `HandRenderer` flips its context once instead of `Glove` converting the metrics, so the numbers match the source files. There is no `tipInContent`; `Art.tip` and `Art.armTransform` are used directly.
- The parser also rejects group transforms other than `translate` and `scale`.
- Incremental `swift test` builds with only the Command Line Tools lose the Swift Testing macro plugin. `scripts/test.sh` passes the plugin path explicitly.
