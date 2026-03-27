# Pivot

Pivot is a personal macOS project for switching windows from the keyboard.

I built it for my own workflow, and it currently focuses on a compact launcher, window search, and a small JavaScript runtime for custom hotkeys and basic window actions.

## What It Does

- Global shortcut to open a compact launcher
- Search and activate open application windows
- Menu bar app with settings and runtime status
- JavaScript runtime for custom hotkeys
- Focused window actions like move, maximize, and restore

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

## Notes

- This is a personal project, not a polished commercial product
- It is developed for my own use first
- I may keep changing it when my workflow changes

## Docs

- Product: `docs/product.md`
- Technical design: `docs/technical-design.md`
- JS runtime API: `docs/js-api.md`
- Runtime validation notes: `docs/runtime-validation.md`
