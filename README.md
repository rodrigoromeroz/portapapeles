# Portapapeles

A tiny clipboard history for the macOS menu bar. "Portapapeles" is Spanish for clipboard.

I built it because the Spotlight clipboard history only keeps a few hours and has no direct shortcut. I wanted the last 50 things I copied, one key away.

## Features

- Copy with Cmd + C as usual. The app saves it.
- **Ctrl + P** opens a floating window (Spotlight style). Press it again to close.
- Type to filter. Arrows + Enter, click or **⌘1–⌘9** → copies the item and closes. Then Cmd + V to paste.
- **⌘⌫** deletes the selected item. **Esc** or a click outside closes the window.
- History survives restarts (last 50 text copies).

## Privacy

- Everything stays on your Mac: `~/Library/Application Support/Portapapeles/history.json`. No network.
- It ignores what password managers copy (`org.nspasteboard.ConcealedType` and similar).
- It needs no Accessibility permission. That's why it doesn't paste for you.

## Technology Stack

- **Language**: Swift, one file.
- **UI**: AppKit.
- **Shortcut**: a Carbon global hotkey.
- **Build**: `swiftc` from the Command Line Tools. No Xcode project, no dependencies.

## Build

```bash
./scripts/build.sh
```

The app ends up in `build/Portapapeles.app`. Requires macOS 14+ on Apple Silicon. The app is ad-hoc signed, so it's meant to be built on the Mac where you'll use it.

## Limits

- Text only (no images or files).
- If another app already uses Ctrl + P, the shortcut won't register.
