# Shutter Action

<img src="ShutterAction/Assets.xcassets/Logo.imageset/Logo.png" width="96" alt="Shutter Action logo">

A small iOS app that turns the iPhone **Camera Control** button into a launcher for any shortcut. Press the button and your chosen shortcut runs right away.

## How it works

- **Camera Control press** (or tapping the app icon): Shutter Action opens and immediately runs the shortcut you picked, then quits so every press starts fresh.
- **Phone locked**: the capture extension asks you to unlock, then hands off to the app, which runs the shortcut.
- **Choosing the shortcut**: long-press the app icon and tap *Choose Shortcut*, run the **Choose Camera Control Shortcut** action from the Shortcuts app, or ask Siri to "Change my Shutter Action shortcut".

## Targets

| Target | What it does |
| --- | --- |
| `ShutterAction` | Main app: setup screen, launch handling, runs the shortcut through `shortcuts://run-shortcut` |
| `ShutterCapture` | Locked Camera Capture extension, so the button works from the Lock Screen |
| `ShutterWidgets` | Control Center control tied to the capture intent (iOS requires one for Camera Control apps) |
| `Shared` | `ShutterCaptureIntent`, used by the app, the extension and the widget |

## Setup on your iPhone

1. Build and run the `ShutterAction` scheme on your iPhone (iOS 18 or later, iPhone 16 or later for Camera Control).
2. **Settings › Camera › Camera Control** → choose Shutter Action.
3. Open the app and pick a shortcut. Optional: create a shortcut named **Shutter Action Sync** with *Get My Shortcuts → Combine Text (New Lines) → Stop and Output*, then tap *Sync list from Shortcuts* to fill the picker.

## URL scheme

| URL | Effect |
| --- | --- |
| `shutteraction://run` | Run the chosen shortcut |
| `shutteraction://setup` | Open the shortcut picker |

## Building it yourself

Change the Team and the bundle identifiers (`com.scottcline.ShutterAction…`) under *Signing & Capabilities* to your own before building.
