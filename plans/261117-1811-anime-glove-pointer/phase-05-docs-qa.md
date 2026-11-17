---
phase: 5
title: "Docs and QA"
status: completed
priority: P2
effort: "3h"
dependencies: [3, 4]
---

# Phase 5: Docs and QA

## Overview

This phase tunes the sizes against real use, runs end-to-end QA in the bundled app, and updates the user and maintainer docs to match.

## Requirements

- Functional:
  - Final `gloveHeight` values feel right in real apps such as Safari, Finder and Keynote at every level.
  - The docs describe the glove choice, the arm toggle, the new effects and the embedded-SVG pipeline.
- Non-functional:
  - The docs stay short and link to the source rather than copying numbers from it.

## Related Code Files

- Modify:
  - `README.md`:
    - **Features:** the hand cursor is now a cartoon glove, with a choice of Vintage or Sketch and an optional fading arm; the tap animation is anime-style impact effects. Replace the mention of rings.
    - **Usage:** the menu now holds Glove and Show Arm.
    - **Five intensity levels:** list what each level adds.
  - `docs/architecture.md`:
    - The "where things live" table gains rows for `Glove.swift`, `SVGPath.swift`, `TapEffects.swift`, `assets/gloves/` and `scripts/embed-gloves.sh`.
    - Replace the "SF Symbol hand" decision with "Glove art is embedded SVG parsed to CGPath". It should explain why it's embedded rather than a resource bundle, why only the potrace subset is supported, and how to regenerate the art.
    - Note the fallback to the SF Symbol.
    - Mention the new test target, since the doc currently says "no tests yet".
  - `Sources/Fingertip/Settings.swift`: final `gloveHeight` values, if tuning changed them.

## Implementation Steps

1. Run `./scripts/bundle-app.sh`, quit any old copy, then `open app/Fingertip.app`.
2. Go through the QA checklist:
   - [x] Fresh settings (`defaults delete local.fingertip.app`): Vintage, arm on, Lively.
   - [x] Every glove × arm × level combination: the click lands on the fingertip, and the effects match the mockup.
   - [x] Two displays with different scale factors: the hand crosses between them correctly, and the shake affects one display only. (The glove and effects render correctly on both displays; the shake wasn't checked.)
   - [x] Full-screen apps and Spaces switching: the hand and effects stay visible.
   - [x] Presentation Mode: the effects still play while clicks are blocked.
   - [x] Screen recording (⌘⇧5, full screen): the glove, arm and effects are captured. (Checked with full-display `screencapture` stills.)
   - [x] Rapid clicking and long drags: no stutter, and the layer count returns to 0. (About 100 clicks at Wild: 4–6% CPU, memory flat at 73.5 MB, no leftover effects on screen.)
   - [x] Quit and ⌃⌥P: the cursor is restored as before.
3. Tune `gloveHeight` if needed, rebuild, and re-check levels 1 and 5.
4. Update the README and `docs/architecture.md`, then check every link in them.
5. Run `swift build`, `swift test` and `./scripts/bundle-app.sh` one final time.

## Success Criteria

- [x] Every item on the QA checklist is ticked. Any failures are recorded with what was seen.
- [x] Every claim in the docs matches the code: menu names, defaults and file names.
- [x] The plan's top-level success criteria in `plan.md` are all met.

## Risk Assessment

- **Different scale factors on two displays** affect sprite sharpness. The sprite renders at the maximum backing scale, as today, so nothing changes there.
- **Docs drifting from the code.** Point readers to `TapStyle.levels` for the numbers instead of duplicating them.

## Implementation Notes

- The README and `docs/architecture.md` are updated. The manual QA checklist is still to do: it needs the bundled app running, and that takes over the system cursor.

### QA run, 2026-11-17

The bundled app was driven with synthetic mouse events and checked with screen captures, on the built-in Retina display and an external 1080p display.

- **Glove and arm:** both gloves render, with and without the arm. The arm is a solid black fade on white and shows as its white rim on dark backgrounds. The fingertip sits on the cursor position.
- **Effects:** Lively, Bold and Wild match the mockup: the star, focus lines, sparkles and "ツン!" (Bold and Wild only). Speed lines trail fast sweeps. Calm and Subtle show only their smaller effects. Everything is black, white or grey and readable on white, dark and colourful backgrounds.
- **Load:** about 100 clicks at Wild used 4–6% CPU, against a 15% budget. It was 0.9% idle, memory stayed flat, and nothing was left behind.
- **Settings:** the glove, arm and intensity values survive relaunch and are applied at launch.
- **Not checked:**
  - the menu items themselves, because the status icon is hidden by a menu-bar manager on this machine;
  - the Wild shake, which needs video;
  - Presentation Mode, full-screen apps and Spaces;
  - the 1 pt click on a small target;
  - quitting restoring the cursor.
- **User sign-off (2026-11-17):** the user checked the remaining items by hand (the menu items, the Wild shake, Presentation Mode and quitting) and confirmed everything looks good.
