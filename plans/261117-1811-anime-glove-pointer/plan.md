---
title: "Anime glove pointer"
description: "Replace the SF Symbol hand with two traced cartoon gloves, a fading black arm, and anime-style tap effects."
status: completed
priority: P1
effort: "2-3d"
tags: [overlay, rendering, core-animation, menu]
created: 2026-11-17
---

# Anime glove pointer

## Overview

Fingertip currently draws the SF Symbol `hand.point.up.left.fill` with a ring ripple on each click. This plan replaces that with a cartoon glove seen from the back of the hand, in black, white and grey only. A black arm fades out from the cuff, and anime-style effects play on each tap. The look was settled in an interactive mockup. That mockup is the visual reference for every phase:

- Mockup (both gloves, all effects): [assets/anime-pointer-mockup.html](./assets/anime-pointer-mockup.html)
- Glove I, Vintage (default): [assets/glove-vintage.svg](./assets/glove-vintage.svg)
- Glove F, Sketch: [assets/glove-sketch.svg](./assets/glove-sketch.svg)

These copies were taken from the session scratchpad. Phase 1 moves the SVGs to `assets/gloves/` at the repo root.

## Decisions already made

| Decision | Value |
|---|---|
| Gloves | Two choices in the menu: **Vintage** (glove I) is the default and **Sketch** (glove F) is the alternative. Both show the back of the hand. |
| Palette | Black `#111`, white `#fff` and two greys only. The yellow ripple goes away. |
| Arm | A black arm with a thin white rim comes out of the cuff and fades to transparent. It's on by default, with a **Show Arm** menu toggle. |
| Tap effects | Drawn in code: impact star, focus lines, sparkles, speed lines while moving, the word "ツン!" on Bold and Wild only, and a screen shake on Wild only. |
| Art in the glove | No sparkle is baked into the glove art; the tap effects provide it. |
| Rendering | The glove stays vector. The SVG path data is embedded as Swift strings and parsed into `CGPath`s, with no resource bundle (see Phase 1). |

## Phases

| # | Phase | Status |
|---|-------|--------|
| 1 | [Glove art and path parser](./phase-01-glove-art.md) | Completed |
| 2 | [Glove and arm sprite](./phase-02-glove-sprite.md) | Completed |
| 3 | [Menu and settings](./phase-03-menu-settings.md) | Completed |
| 4 | [Anime tap effects](./phase-04-anime-effects.md) | Completed |
| 5 | [Docs and QA](./phase-05-docs-qa.md) | Completed |

The phases run strictly in order, 1 → 2 → 3 → 4 → 5. Phases 2, 3 and 4 all edit `Settings.swift` and `OverlayController.swift`, so they must not run in parallel.

```mermaid
flowchart LR
  A[assets/gloves/*.svg] --> B[scripts/embed-gloves.sh]
  B --> C[GloveArt.swift<br/>embedded SVG + metrics]
  C --> D[SVGPath parser → CGPath layers]
  D --> E[HandRenderer: glove + arm → HandSprite]
  F[Settings: glove, showArm, intensity] --> E
  E --> G[OverlayController hand layer]
  F --> H[TapEffects: star, focus lines, sparkles, ツン!, speed lines, shake]
  H --> G
  I[AppDelegate menu: Glove ▸, Show Arm] --> F
```

## Success criteria

- [x] On first launch the Vintage glove shows with the arm. The click lands exactly on the fingertip, within 1 pt.
- [x] The menu offers Glove ▸ Vintage / Sketch and a Show Arm toggle. Both settings take effect immediately and persist across relaunch.
- [x] Every intensity level plays the effects listed in the mockup's `LEVELS` table. "ツン!" appears only on Bold and Wild, and the shake happens only on Wild.
- [x] Nothing on screen uses colour. Effects stay readable on both light and dark backgrounds.
- [x] `swift build` and `swift test` (via `scripts/test.sh`) pass. `./scripts/bundle-app.sh` produces an app that runs from `app/`.
- [x] Rapid clicking, at 10 clicks per second for 10 s, causes no visible stutter and leaves no orphaned effect layers.
- [x] README and `docs/architecture.md` describe the new look and the new menu items.

## Out of scope

- Custom or user-imported gloves, colour themes, or a size slider.
- Showing the glove in the menu-bar icon. The SF Symbol icon stays.
- A launch-at-login option, and signing or notarization changes.

<!-- slug: anime-glove-pointer -->
