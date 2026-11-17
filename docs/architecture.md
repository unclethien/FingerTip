# Architecture and design decisions

Fingertip is a single Swift Package Manager executable target ([`Package.swift`](../Package.swift)) built on AppKit, Core Animation, Carbon and AVFoundation. It has no third-party dependencies. Unit tests (Swift Testing) live in [`Tests/FingertipTests/`](../Tests/FingertipTests/) and run with [`scripts/test.sh`](../scripts/test.sh). This page explains where things live and why they work the way they do; the source is the authority on behavior.

## Where things live

| Concern | Owner |
|---|---|
| App startup, accessory (no Dock icon) policy | [`main.swift`](../Sources/Fingertip/main.swift) |
| Menu, hotkey bindings, wiring between parts | [`AppDelegate.swift`](../Sources/Fingertip/AppDelegate.swift) |
| Overlay windows, hand tracking, tap animation, speed lines | [`OverlayController.swift`](../Sources/Fingertip/OverlayController.swift) |
| Hand bitmap (glove plus fading arm) and fingertip hotspot | [`HandRenderer.swift`](../Sources/Fingertip/HandRenderer.swift) |
| Glove list, hotspot and cuff metrics | [`Glove.swift`](../Sources/Fingertip/Glove.swift) |
| Glove artwork (source SVGs) | [`assets/gloves/`](../assets/gloves/) |
| Embedded glove SVG text (generated) | [`GloveArt.generated.swift`](../Sources/Fingertip/GloveArt.generated.swift), from [`scripts/embed-gloves.sh`](../scripts/embed-gloves.sh) |
| SVG path parsing into `CGPath` | [`SVGPath.swift`](../Sources/Fingertip/SVGPath.swift) |
| Anime tap effects (star, focus lines, sparkles, "ツン!", speed lines, shake) | [`TapEffects.swift`](../Sources/Fingertip/TapEffects.swift) |
| Click detection and Presentation Mode | [`ClickMonitor.swift`](../Sources/Fingertip/ClickMonitor.swift) |
| System cursor hiding | [`CursorHider.swift`](../Sources/Fingertip/CursorHider.swift) |
| Knock sound synthesis and playback | [`KnockSound.swift`](../Sources/Fingertip/KnockSound.swift) |
| Global hotkeys | [`HotKeys.swift`](../Sources/Fingertip/HotKeys.swift) |
| Persisted preferences (including glove and arm) and intensity presets (`TapStyle.levels`) | [`Settings.swift`](../Sources/Fingertip/Settings.swift) |
| App bundle, `Info.plist`, bundle identifier, signing | [`scripts/bundle-app.sh`](../scripts/bundle-app.sh) |

## Decisions

### The hand is an overlay, not a custom cursor

macOS only shows an app's custom cursor while that app is frontmost, and a cursor image can't be animated freely. Fingertip instead draws the hand in one transparent, click-through window per display, at cursor window level, joined to all Spaces and full-screen apps. Because it's a real window, it appears in full-screen captures and screen shares but not in single-window shares.

Overlays are rebuilt whenever the display configuration changes.

### Hiding the system cursor relies on private API

`CGDisplayHideCursor` only works while the calling app is frontmost, and Fingertip never is. Setting the private WindowServer connection property `SetsCursorInBackground` lifts that restriction. Other apps' own hide and show calls can make the cursor visible again, so the overlay's frame loop re-hides it whenever WindowServer reports it visible.

Constraints that follow from this:

- The symbols are looked up at runtime with `dlsym`, so a missing symbol degrades to "hand drawn over a visible cursor" instead of a crash.
- Showing the cursor again loops until WindowServer reports it visible, because hide calls stack and a single show may not undo them all. This is what prevents the cursor getting stuck hidden after quitting or toggling the hand off.

### Normal clicks use a passive monitor; Presentation Mode uses an event tap

Normal mode uses a global `NSEvent` monitor, which needs no permission and can't interfere with clicks. Presentation Mode has to swallow clicks, which only a `CGEventTap` can do, and that requires Accessibility permission. The tap is created only while Presentation Mode is on, so users who never turn it on are never asked for the permission.

The tap always passes through clicks over the menu bar. Otherwise a user in Presentation Mode could not reach the menu to turn it off. Presentation Mode is also not persisted, so a relaunch never starts with clicks blocked.

### Hotkeys use Carbon

`RegisterEventHotKey` delivers global shortcuts without Accessibility or Input Monitoring permission, which an `NSEvent` key monitor would need.

### The glove is embedded SVG, drawn as vector paths

The gloves are potrace-traced SVGs in `assets/gloves/`. `scripts/embed-gloves.sh` copies them into `GloveArt.generated.swift` as string literals, and `SVGPath` parses them into one `CGPath` per colour layer. The art is embedded rather than shipped as a SwiftPM resource because `Bundle.module` expects a resource bundle that `scripts/bundle-app.sh` doesn't copy, and a bundle at the root of the `.app` would break the code signature.

- **Regenerating the art.** After changing a file in `assets/gloves/`, run `./scripts/embed-gloves.sh` and commit the generated file. A new glove also needs a case and hand-measured metrics (fingertip, arm origin, angle and width) in `Glove.swift`.
- **Only the potrace subset is supported:** a `viewBox`, `<g>` layers with a `translate`/`scale` transform and a hex `fill`, and paths using `M L C Z` (absolute or relative). Anything else makes the parse fail. Potrace marks holes with reverse winding, so layers are filled with the non-zero rule.
- **Coordinates stay in SVG space** (y down). `HandRenderer` flips its context once, so the metrics in `Glove.swift` read the same as the source files.
- **Rendering.** The glove, and the arm behind it, are drawn once per intensity, glove or arm change, at the highest display scale. The arm's fade is in the alpha channel, so it disappears over any background. The anchor comes straight from the fingertip metric, so taps pivot exactly at the click point.
- **Fallback.** If the art ever fails to parse, the hand falls back to the `hand.point.up.left.fill` SF Symbol that earlier versions used.

### Tap effects are Core Animation layers

Each effect is a small `CAShapeLayer` tree with sampled key-frame animations. The effect timings come from the HTML mockup the look was designed in. The layers remove themselves when their animations finish. Each overlay has a `stage` layer holding `fxBack`, the hand and `fxFront`; the Wild shake is an additive animation on that stage, so it doesn't fight the per-frame hand position updates. Speed lines are skipped once an overlay has too many live effect layers (`TapEffects.layerBudget`). The "ツン!" word is built from glyph outlines (Hiragino Sans W8, or the system font cascade) because `CATextLayer` can't outline text.

### The knock sound is synthesized

The knock is generated in code (decaying sine partials plus a short noise click) at three slight pitch variations, so there are no audio files to ship and repeated taps don't sound identical. A small pool of player nodes lets rapid clicks overlap instead of cutting each other off.

## Constraints

- **Minimum macOS 14**, set in both `Package.swift` and the bundle's `Info.plist`.
- **Swift 5 language mode** on a Swift 6 toolchain. Swift 6 mode rejects some C globals the code uses (such as `kAXTrustedCheckOptionPrompt`) as not concurrency-safe.
- **Command Line Tools test workaround.** Incremental `swift test` builds lose the Swift Testing macro plugin, so `scripts/test.sh` passes its path explicitly.
- **Ad-hoc signing.** The bundle identifier is `local.fingertip.app`. Accessibility grants are tied to the code signature, so each rebuild may need the permission re-granted. Public distribution needs Developer ID signing and notarization.
