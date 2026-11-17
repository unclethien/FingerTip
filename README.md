# Fingertip

A macOS menu-bar app that replaces your cursor with a cartoon pointing glove that taps, with anime-style effects, when you click. It's meant for demos, screen recordings and calls where viewers need to see exactly where and when you click.

## Features

- **Glove cursor.** A white cartoon glove follows the pointer on every display and the system cursor is hidden. Clicks, drags and selections still reach apps as usual. There are two gloves, **Vintage** (the default) and **Sketch**, both drawn in black, white and grey. A black arm fades out from the cuff; you can turn it off.
- **Anime tap effects.** Each click squashes and tilts the glove and bursts an impact star at the fingertip. Higher levels add focus lines, sparkles, speed lines that trail fast movement, a "ツン!" sound word (Bold and Wild) and a short shake (Wild). Clicking quickly makes taps livelier.
- **Five intensity levels**, from Subtle to Wild, which control glove size, bounce, tilt and how many effects play. The per-level values live in `TapStyle.levels` in [`Settings.swift`](Sources/Fingertip/Settings.swift).
- **Knock sound.** A synthesized wooden knock that you can switch off and set the volume for. It plays through the default output device, so calls that share system audio pick it up.
- **Presentation Mode.** Clicks only animate the hand and never reach the app underneath. The keyboard still works, and the menu bar stays clickable so you can always reach the menu.
- **Visible in captures.** The hand appears in full-screen recordings and screen shares. Sharing a single window leaves it out.

## Requirements

- macOS 14 (Sonoma) or later
- A Swift 6 toolchain (Xcode 16 or later, or the matching Command Line Tools)

## Build and run

```sh
./scripts/bundle-app.sh
open app/Fingertip.app
```

[`scripts/bundle-app.sh`](scripts/bundle-app.sh) builds a release binary and wraps it in an ad-hoc signed `app/Fingertip.app`. Quit any running copy before you launch a new build, or you'll get two hands.

For a quick debug run without the bundle, `swift run` works too. macOS then attributes permissions to your terminal app rather than to Fingertip.

Run the tests with `./scripts/test.sh`. It wraps `swift test` and works around a Command Line Tools issue where incremental test builds lose the Swift Testing macro plugin.

## Usage

Fingertip runs from the menu bar (the hand icon) and has no Dock icon.

| Action | Shortcut |
|---|---|
| Show or hide the hand | ⌃⌥P |
| Toggle Presentation Mode | ⌃⌥T |

The menu also holds the intensity, glove (Vintage or Sketch), **Show Arm**, tap sound and volume settings, plus **Quit Fingertip**, which restores the normal cursor. The icon turns orange while Presentation Mode is on.

Settings persist between launches. Presentation Mode deliberately doesn't, so a relaunch never starts with clicks blocked.

### Permissions

The hand, the hotkeys and the sound need no permissions. Presentation Mode needs **Accessibility** access, because blocking clicks requires an event tap. Fingertip asks the first time you turn it on. You can also enable it in System Settings › Privacy & Security › Accessibility.

## Known limitations

- **The cursor hiding uses private macOS APIs.** Hiding the cursor while another app is in front isn't possible with public APIs. If a future macOS removes the private calls, the hand still works but your normal cursor shows underneath it.
- **Brief cursor flicker.** Other apps sometimes show the cursor again (text fields do this while you type). Fingertip hides it again on the next frame, so you may see a one-frame flicker.
- **Ad-hoc signing only.** macOS may forget the Accessibility permission after each rebuild. Remove Fingertip from the Accessibility list and add it again if Presentation Mode stops working. Distributing the app to other people needs a Developer ID signature and notarization, which the build script doesn't do.
- No launch-at-login option.

## Troubleshooting

- **The cursor is stuck hidden.** Quit Fingertip from its menu, or press ⌃⌥P. Both keep showing the cursor until macOS reports it visible. If the app is unresponsive, quit it from Activity Monitor; macOS restores the cursor when the process exits.
- **Presentation Mode won't turn on.** Fingertip needs Accessibility permission (see [Permissions](#permissions)). After a rebuild, re-grant it as described under Known limitations.
- **Reset all settings:** `defaults delete local.fingertip.app`

## Project layout

All code lives in [`Sources/Fingertip/`](Sources/Fingertip/), with the app entry point in `main.swift` and the menu and hotkey wiring in `AppDelegate.swift`. The glove artwork is in [`assets/gloves/`](assets/gloves/) and tests are in [`Tests/FingertipTests/`](Tests/FingertipTests/). [docs/architecture.md](docs/architecture.md) maps the remaining files and explains the main design decisions.

## License

[MIT](LICENSE)
