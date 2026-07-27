# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

KeyCounter is a macOS app that monitors global keyboard events via the CGEvent
tap API and visualises them. It runs as a proper `.app` bundle, not an Xcode
project — sources are compiled directly with `swiftc` from a handful of `.swift`
files.

Features:
- Real-time keyboard heatmap (viridis gradient, 95th-percentile clamp).
- Bar-graph view: per-hour totals for today, or per-day totals for the last 30 days.
- Today vs. All-Time toggle (All-Time survives pruning via a lifetime rollup).
- Persistent per-day storage in `~/Library/Application Support/KeyCounter/`.
- 30 days of per-day detail with automatic pruning.
- Resizable window; the keyboard scales to fit, frame is autosaved.
- Closing the window hides it; the tracker keeps running in the background.

## Build & Development Commands

**Build the application:**
```bash
./build.sh
```

Creates a `KeyCounter.app` bundle with:
- Compiled binary in `Contents/MacOS/keycounter`
- App icon (`AppIcon.icns`) in `Contents/Resources/`
- `Info.plist` with bundle metadata
- Code-signs with `KeyCounter Self-Signed` identity if available (run
  `./setup_signing.sh` once to create it — this is what keeps Accessibility
  permission across rebuilds), otherwise falls back to ad-hoc signing.

**Generate/regenerate the app icon:**
```bash
./generate_icon.sh
```
Creates a retro keyboard-key styled icon using ImageMagick.

**Package as DMG:**
```bash
./build_dmg.sh
```

**Run the application:**
```bash
open KeyCounter.app
# or directly:
./KeyCounter.app/Contents/MacOS/keycounter
```

## Architecture

The app is split into small files, each holding one focused type. `build.sh`
compiles `./*.swift` as one whole module, so source order does not matter.

### Files

- **main.swift** — `NSApplication` entry point. Creates `AppDelegate`, sets
  `.regular` activation policy, runs the app.
- **AppDelegate.swift** — `AppDelegate: NSObject, NSApplicationDelegate,
  NSWindowDelegate`. Owns the `Store` and `EventTracker`, builds the menu and
  window, wires up timers (refresh, save, tap-health monitor), handles the
  toggle buttons, and routes `windowShouldClose` to hide-instead-of-close.
  `tick()` is the redraw gate: it bails out unless the window is visible and
  `store.revision` moved (or `needsRedraw` was set by a mode toggle), so an
  idle app in the background does no drawing at all. Subviews and buttons use
  autoresizing masks; the window frame is autosaved under
  `KeyCounterMainWindow`.
- **EventTracker.swift** — `EventTracker`. Manages the `CGEvent.tapCreate`
  session-level tap. `ensureRunning()` is idempotent and is also called every
  2s by a monitor timer to recover if macOS disables the tap; on top of that
  the callback handles `tapDisabledByTimeout` / `tapDisabledByUserInput` and
  re-enables the tap immediately. Tracks pressed keys to deduplicate
  auto-repeat (cleared whenever the tap is (re)created, since held keys are
  unknowable across a gap). Caps Lock (keycode 57) is special-cased because
  macOS only emits `flagsChanged` on press, never on release. `isTrusted`
  returns the value cached by the last `ensureRunning()` — cheap to poll from
  the redraw path; on first-ever launch it triggers the system permission
  prompt once via `AXIsProcessTrustedWithOptions`.
- **Store.swift** — `Store` and `DailyStats`. Per-day buckets keyed by
  `yyyy-MM-dd`. Each day records `totalKeys`, `keyCounts: [UInt16: Int]`, and
  `hourCounts: [Int: Int]` (0…23). Persists to
  `~/Library/Application Support/KeyCounter/keycounter_data.json` (atomic
  write); `init(directory:)` can point it elsewhere for tests. The day key and
  hour-of-day are cached until the next hour boundary instead of being
  recomputed per keystroke, `allTime` is memoised, `revision` counts recorded
  keys for the redraw gate, and `save()` is a no-op when nothing changed.
  On-disk format is `FileV2 {version, days, lifetime}`; `load()` also reads the
  v1 bare `[String: DailyStats]` dictionary and the older
  `{currentDay, dailyStats}` `LegacyFile`, so migration is one-shot on next
  save. `prune()` enforces 30-day retention on load and save, folding expired
  days into `lifetime` so All-Time totals never shrink.
- **Layout.swift** — `KeyboardLayout` enum, pure data. Builds a static
  `[KeyRect]` for a full keyboard (function row, alphanumeric block, arrow
  cluster, nav cluster, numpad) using a `unit`/`spacing`/`padding` grid.
  Exposes `canvasSize` so the window can size itself.
- **HeatmapView.swift** — `KeyboardView: NSView`. Draws `KeyboardLayout.keys`
  filled with a viridis colour derived from `counts[keycode]`. Uses log scaling
  and a 95th-percentile clamp so a single outlier (Backspace, Space) doesn't
  flatten the rest of the keyboard. Applies an `NSAffineTransform` that scales
  the fixed-size layout to the view bounds, and picks black or white key labels
  by the fill's perceived brightness. Stateless across redraws — the delegate
  pushes a new count dictionary via `update(counts:)`.
- **GraphView.swift** — `GraphView: NSView`. Bar chart with axis labels and a
  "nice" axis ceiling. Reused for two modes: 24 hourly bars (today) or 30
  daily bars (all-time, last 30 days). Bar labels are decimated based on the
  slot width available at the current window size.

### Data Flow

```
CGEvent tap → EventTracker.handle()
            → onKey closure → AppDelegate
            → Store.recordKey() → today's DailyStats, revision += 1
                                   ↓
                        refresh timer (0.2s)
                                   ↓
                   AppDelegate.tick() — bails unless the window is
                   visible AND revision/mode changed since last paint
                                   ↓
                AppDelegate.refreshView()
                                   ↓
                   KeyboardView or GraphView
```

### Timers

All in `AppDelegate.startTimers()`, kept in a `timers` array:
- refresh — 0.2s, `tick()`; repaints only when something changed.
- save — 60s, `store.save()`; a no-op when nothing changed.
- monitor — 2s, `tracker.ensureRunning()` to recover a disabled tap.

### macOS-Specific Notes

- **App bundle**: file I/O uses `FileManager.default.urls(for:
  .applicationSupportDirectory, …)`. Never use relative paths — the bundle's
  CWD is `/`. Note that this API ignores `$HOME`: to exercise `Store` against
  throwaway data, pass `Store(directory:)`, never a fake `HOME` env var.
- **Accessibility**: required for the event tap. The app stays alive when
  permission is missing and just shows "waiting for Accessibility permission"
  in the title; `ensureRunning()` polls so granting permission in System
  Settings activates the tap without a restart.
- **Code signing identity**: use `setup_signing.sh` to create a persistent
  self-signed cert. Without it, TCC re-prompts after every rebuild because
  the ad-hoc signature changes.
- **Memory bridge**: `CGEvent.tapCreate` callback receives an opaque
  `userInfo`; we bridge via `Unmanaged.passUnretained(self).toOpaque()` /
  `Unmanaged<EventTracker>.fromOpaque(refcon).takeUnretainedValue()`.
- **Window lifecycle**: `isReleasedWhenClosed = false`, and
  `windowShouldClose` returns `false` after `orderOut(nil)` — so closing the
  window hides it; the tracker keeps recording.

## Data Files (Runtime)

All in `~/Library/Application Support/KeyCounter/`:
- `keycounter_data.json` — `{version: 2, days: [String: DailyStats] keyed by
  `yyyy-MM-dd`, lifetime: DailyStats}`. Auto-saved every 60s (only if
  something changed), on window close, and on app termination. Older v1 and
  legacy layouts are read transparently and rewritten as v2 on the next save.

There is no stats-export-on-exit anymore — historical data lives in the JSON
file and is visualised via the All-Time view and the daily-totals graph.
