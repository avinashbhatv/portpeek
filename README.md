# PortPeek

> Website: https://avinashbhatv.github.io/portpeek/ · Download: https://github.com/avinashbhatv/portpeek/releases/latest
> Source code is in [`app/`](app/); the website files are at the repo root.


A tiny macOS menu-bar app that answers "what is using this port?" and "what is eating my battery?" without a terminal.

- **Ports** — every listening port with the process, pid and user. Type a number to search; if nothing uses it, PortPeek says the port is free. Free a port politely (SIGTERM first) or force it.
- **Busy** — top CPU / battery consumers, measured over a short sample.
- **Dev** — running Docker containers, `ssh -L` tunnels and VMs (VMware Fusion, Parallels, UTM, Multipass), with a stop/close action.
- Refreshes every 3 seconds, only while the popover is open. No accounts, no network access, no telemetry.

## Requirements

macOS 13 or later. Apple Silicon and Intel.

## Build

```bash
swift build -c release          # binary
scripts/build-app.sh            # universal PortPeek.app + PortPeek-1.0.0.dmg
```

The app is ad-hoc signed. On first launch macOS may need **right-click → Open** (or `xattr -dr com.apple.quarantine /Applications/PortPeek.app`).

## Layout

```
PortPeek/Core/       Models, Scanner (lsof / docker / ps), Parsers, Shell
PortPeek/Views/      Ports, Busy and Dev tabs, popover
PortPeek/Resources/  App icon
PortPeekTests/       Parser tests
scripts/build-app.sh App + DMG packaging
```

© 2026 - Avinash Bhat
