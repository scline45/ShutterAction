# Shutter Action

<img src="ShutterAction/Assets.xcassets/Logo.imageset/Logo.png" width="96" alt="Shutter Action logo">

A small iOS app that turns the iPhone **Camera Control** button into a launcher for any shortcut, or a direct link into another app. Press the button and your choice runs right away.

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
3. **Add the sync shortcut** so the app can see your shortcuts: [Get Shutter Action Sync](https://www.icloud.com/shortcuts/cf2c3dae03044021accf83c0d4d8348e). Keep its name exactly *Shutter Action Sync*.
   (To build it yourself instead: *Get My Shortcuts → Combine Text (New Lines) → Stop and Output*.)
4. Open the app, tap *Sync list from Shortcuts*, and pick the shortcut Camera Control should run.

## Opening apps directly (no Shortcuts stop)

Instead of a shortcut, Camera Control can open a link straight into another app. That skips the Shortcuts app entirely. Pick one under **Open an app directly** on the setup screen, or paste your own link.

| App | Option | Link(s) tried, in order | Status |
| --- | --- | --- | --- |
| Claude | Open | `claude://` | Documented |
| Claude | New Code session | `claude://code/new` | Documented (needs Claude Code) |
| Claude | Voice mode | `claude://voice`, `claude://claude.ai/new?voice=true` | Best guess |
| ChatGPT | Open | `chatgpt://` | Documented scheme |
| ChatGPT | Voice mode | `chatgpt://voice`, `chatgpt://chatgpt.com/?voice=true` | Best guess |
| Whisper Memos | Open | `whispermemos://`, `whisper-memos://`, `whispermemo://` | Best guess |
| Whisper Memos | Start recording | `whispermemos://record`, `whispermemos://start-recording`, `whisper-memos://record` | Best guess |
| Drafts | New draft | `drafts://x-callback-url/create?text=&allowEmpty=true` | Documented |
| Drafts | Dictate | `drafts://x-callback-url/dictate` | Documented |
| Duet | Open | `claude-duet://`, `duet://`, `claudeduet://` | Best guess |
| Duet | Voice mode | `claude-duet://voice`, `duet://voice`, `claudeduet://voice` | Best guess |

**Testing links:** on the setup screen, tap **Test the links**. Each link shows whether a matching app is installed and has its own **Try** button. After a link opens another app, switch back to Shutter Action and mark it *Right screen*, *App only* or *Didn't open*. Returning from a test never runs your Camera Control action. **Use** makes that exact link the Camera Control action.

iOS only reports whether some app accepted a link, not whether it understood the path. So a "best guess" voice link may just open the app's home screen. ChatGPT, Claude and Whisper Memos publish their voice/recording modes as **Shortcuts actions**, so for those, a shortcut is the reliable route.

## URL scheme

| URL | Effect |
| --- | --- |
| `shutteraction://run` | Run the chosen shortcut |
| `shutteraction://setup` | Open the shortcut picker |

## Building it yourself

Change the Team and the bundle identifiers (`com.scottcline.ShutterAction…`) under *Signing & Capabilities* to your own before building.
