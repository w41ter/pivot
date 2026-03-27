# Pivot

Pivot is a keyboard-first macOS launcher for switching windows, jumping between contexts, and automating desktop actions with JavaScript.

It is built for people who keep many windows open, work mostly from the keyboard, and want a faster path than Mission Control or app-by-app switching.

## Highlights

- Instant launcher summoned by a global shortcut
- Fast window search with ranking, filters, and keyboard navigation
- Background-first macOS app with menu bar status and settings
- JavaScript runtime for desktop hotkeys and window actions
- Focused window automation including move, maximize, and restore

## Product Direction

Pivot is moving beyond a basic window switcher. The long-term product shape is:

- a lightweight launcher for jumping to open windows
- a command surface for settings and runtime controls
- a small automation layer for power-user hotkeys and scripts

## Current Capabilities

- Find and activate application windows
- Run from the background with a summon-on-demand launcher
- Configure a global shortcut in settings
- Load a JavaScript runtime script
- Register runtime hotkeys
- Move the focused window across displays
- Maximize and restore the focused window

## Repository Structure

- `Pivot/`: macOS app source
- `docs/`: product, design, and runtime docs
- `examples/`: sample runtime scripts and hotkey configs
- `Tests/`: unit tests

## Development

Requirements:

- macOS 14+
- Xcode with command line tools
- Swift 6 toolchain

Useful commands:

```bash
make lint
swift test
make build
```

## Docs

- Product: `docs/product.md`
- Technical design: `docs/technical-design.md`
- JS runtime API: `docs/js-api.md`
- Runtime validation notes: `docs/runtime-validation.md`

## Positioning

Pivot is for users who think in windows, contexts, and hotkeys, not icons and dock clicks.
