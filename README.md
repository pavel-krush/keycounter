# KeyCounter for macOS

> **Help wanted with macOS deployment!** I'm not familiar with the macOS
> app distribution story — code signing, notarization, Accessibility
> permission persistence, entitlements, Gatekeeper, DMG packaging,
> Developer ID certificates, any of it. The current `build.sh` /
> `setup_signing.sh` / `build_dmg.sh` scripts are a best-effort guess and
> almost certainly wrong or fragile in places. If you know this corner of
> the platform, PRs and advice are very welcome — especially anything
> that makes Accessibility permission survive rebuilds reliably and lets
> the app be distributed to other people without scary warnings.

## This is not spyware

Yes, the app asks for Accessibility permission. Yes, it sees every key
you press. No, it is not a keylogger.

- **No network code, period.** The source contains zero networking calls.
  `grep` it. There is no client, no telemetry, no analytics SDK, no auto-
  updater, no "phone home" — nothing that could exfiltrate anything.
- **No keystroke history is recorded.** Only aggregate counters per
  keycode (and a per-hour bucket). The on-disk JSON literally cannot
  reconstruct what you typed, because the order and timing are thrown
  away the instant a key is pressed. There is no `[key1, key2, key3, …]`
  list anywhere — just `{ keycode: count }`.
- **All data is local.** Single JSON file in
  `~/Library/Application Support/KeyCounter/`. Delete it and it's gone.

The entire point of this app is to **look at the numbers**. That's it.
Counts of how many times you hit `E` today, how the heatmap looks after
a week, which hour of the day you type the most. Numbers. Everyone loves
numbers. Love the numbers.

A macOS app that tracks every key you press and visualises it as a keyboard
heatmap and per-hour / per-day bar charts. Written in Swift, no Xcode project
— just `./build.sh`.

## Features

- **Global keyboard monitoring** via `CGEvent` tap — captures keys system-wide.
- **Live heatmap** of a full keyboard (viridis gradient, 95th-percentile clamp
  so Backspace doesn't drown out everything else).
- **Bar graphs** — per-hour totals for today, or per-day totals for the last 30 days.
- **Today / All-Time toggle** — All-Time keeps counting even after old days are
  pruned, because their totals are folded into a lifetime rollup.
- **Persistent** per-day storage in `~/Library/Application Support/KeyCounter/`.
- **30-day retention** of per-day detail, with automatic pruning.
- **Resizable window** — the keyboard scales to fit; size and position are
  remembered between launches.
- **Background-friendly**: closing the window hides it; the tracker keeps
  running and stops redrawing while hidden.

![KeyCounter screenshot](screenshot.png)

## Requirements

- macOS 10.14 or later
- Xcode Command Line Tools (for `swiftc`)
- Accessibility permission for the event tap
- ImageMagick (only if you want to regenerate the icon)

## Install

### 1. Install Xcode Command Line Tools (if needed)

```bash
xcode-select --install
```

### 2. (Optional, recommended) Create a stable signing identity

```bash
./setup_signing.sh
```

This creates a self-signed `KeyCounter Self-Signed` cert in your login
keychain. Without it the app is signed ad-hoc, and macOS revokes the
Accessibility permission every time you rebuild.

### 3. Build

```bash
./build.sh
```

Produces `KeyCounter.app` in the project directory.

### 4. (Optional) Package as DMG

```bash
./build_dmg.sh
```

## Usage

### Launching

```bash
open KeyCounter.app
```

### First run — permissions

The app needs Accessibility permission to read keyboard events globally.

1. On first launch macOS shows the permission prompt.
2. Open **System Settings → Privacy & Security → Accessibility**.
3. Enable **KeyCounter**.
4. The app picks up the permission within ~2 seconds (no restart needed).

Until you grant permission the title bar reads
`KeyCounter — waiting for Accessibility permission…`.

### Window

- **Heatmap view** (default): full keyboard, each key coloured by press count.
- **Show Graph** button: switches to a bar chart.
  - With **Today**: 24 bars, one per hour of today.
  - With **All Time**: 30 bars, one per day for the last 30 days.
- **Show All Time / Show Today**: switches between today's stats and the
  lifetime aggregate. (The per-day graph still only reaches back 30 days —
  that's all the per-day detail that is kept.)

Closing the window **hides** it. The tracker keeps running. Reopen via the
Dock icon, or quit via **⌘Q** / `Quit KeyCounter` in the app menu.

## How It Works

1. `EventTracker` creates a session-level `CGEvent` tap for `keyDown`,
   `keyUp`, and `flagsChanged` events.
2. It passes events through unmodified (read-only monitoring), deduplicates
   auto-repeats, and special-cases Caps Lock.
3. Each unique press is recorded into `Store` under today's date, with a
   per-keycode counter and an hour-of-day bucket.
4. A 0.2s timer repaints the active view, but only when the counters actually
   changed and the window is on screen; a 60s timer flushes the store to disk
   atomically (skipped when nothing changed); a 2s timer re-arms the tap if
   macOS ever disables it. The tap also re-arms itself immediately from its own
   callback when macOS sends `tapDisabledBy…`.

## Privacy

- Read-only: events are inspected, never modified or injected.
- 100% local: nothing leaves the machine.
- Storage: a single JSON file at
  `~/Library/Application Support/KeyCounter/keycounter_data.json`.
  Per-day detail older than 30 days is pruned automatically; only its
  anonymous totals survive in the `lifetime` rollup.

## Project Layout

```
keycounter/
├── main.swift           # NSApplication entry point
├── AppDelegate.swift    # Window, menu, timers, view wiring
├── EventTracker.swift   # CGEvent tap + Accessibility handling
├── Store.swift          # Per-day persistence, retention, JSON I/O
├── Layout.swift         # Static keyboard layout (KeyRect array)
├── HeatmapView.swift    # Keyboard heatmap rendering
├── GraphView.swift      # Bar-chart rendering
├── Info.plist           # Bundle metadata
├── build.sh             # swiftc + code-sign → KeyCounter.app
├── build_dmg.sh         # Wraps the .app in a .dmg
├── generate_icon.sh     # ImageMagick → AppIcon.icns
├── setup_signing.sh     # One-time self-signed identity setup
└── AppIcon.icns         # App icon
```

## Troubleshooting

**"Waiting for Accessibility permission…"**
Grant it in **System Settings → Privacy & Security → Accessibility**.
No restart needed — the tap auto-arms within 2 seconds.

**Permission gets revoked on every rebuild**
You're using ad-hoc signing. Run `./setup_signing.sh` once, then `./build.sh`
again.

**Events stop being captured**
macOS sometimes disables the tap (sleep, security events). The 2-second
monitor timer in `AppDelegate` should re-enable it automatically. If not,
quitting and relaunching the app rebuilds the tap.

## License

Personal-use utility. No warranty.
