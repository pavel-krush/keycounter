# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

KeyCounter is a macOS app that monitors global keyboard events via the CGEvent
tap API and visualises them. Plain AppKit, no third-party dependencies, built
from a standard Xcode project driven by a `Makefile`.

Features:
- Real-time keyboard heatmap (viridis gradient, 95th-percentile clamp).
- Bar-graph view: per-hour totals for today, or per-day totals for the last 30 days.
- Today vs. All-Time toggle (All-Time survives pruning via a lifetime rollup).
- Persistent per-day storage in `~/Library/Application Support/KeyCounter/`.
- 30 days of per-day detail with automatic pruning.
- Resizable window; the keyboard scales to fit, frame is autosaved.
- Closing the window hides it; the tracker keeps running in the background.

## Build & Development Commands

Everything goes through the `Makefile`, which wraps `xcodebuild`. Run
`make help` for the list; the ones that matter:

```bash
make                  # Debug   → build/Debug/KeyCounter.app
make release          # Release → build/Release/KeyCounter.app
make run              # Debug build, quit the running instance, launch
make install          # copy the Release build to /Applications
make dmg              # Release build → KeyCounter.dmg
make icon             # regenerate the icon into the asset catalog (ImageMagick)
make signing-identity # one-time self-signed certificate setup
make clean
```

Both configurations sign with the `KeyCounter Self-Signed` identity when it is
in the keychain, otherwise ad-hoc with a warning. A stable signature is what
keeps the Accessibility grant alive across rebuilds; the detection lives in the
`xcbuild` macro in the `Makefile`, not in the project settings (the project
defaults to `CODE_SIGN_IDENTITY = "-"` so a fresh clone builds anywhere).

**Do not "fix" that detection to use `security find-identity -v`.** A
self-signed certificate is always reported as `CSSMERR_TP_NOT_TRUSTED`, so the
valid-only listing hides it and every build silently falls back to ad-hoc —
which breaks Accessibility. `codesign` signs with an untrusted self-signed
identity perfectly well; only the listing is picky.

`xcodebuild` needs a full Xcode. If it dies with `failed to load a required
plug-in`, the system components are stale relative to `Xcode.app`:
`sudo xcodebuild -runFirstLaunch`.

### Project structure

- **KeyCounter.xcodeproj** — hand-maintained `project.pbxproj` with explicit
  file references (no synchronized folders), plus a shared scheme in
  `xcshareddata/xcschemes` so CLI builds need no per-user state. **A new source
  file has to be added to the project**, either via Xcode or by adding a
  `PBXFileReference` + `PBXBuildFile` + an entry in the Sources phase by hand.
- **Sources/KeyCounter/** — all Swift sources.
- **Resources/** — `Info.plist` (values come from build settings via
  `$(PRODUCT_BUNDLE_IDENTIFIER)` etc.) and `Assets.xcassets` with the AppIcon
  image set. `CFBundleIconName` + `ASSETCATALOG_COMPILER_APPICON_NAME` replace
  the old loose `AppIcon.icns`.
- **KeyCounter.entitlements** — sandbox explicitly off. A sandboxed app cannot
  create a session-level event tap, so this must stay that way. Hardened
  runtime is on, which does not affect the tap (Accessibility is TCC, not an
  entitlement).
- **Scripts/** — `generate_icon.sh`, `make_dmg.sh`, `setup_signing.sh`. All are
  invoked through `make`; `generate_icon.py` is a redundant PIL-based twin of
  the shell version, kept only for reference.

Build settings worth knowing: `MACOSX_DEPLOYMENT_TARGET = 12.0` (needed by
`applicationSupportsSecureRestorableState`), `SWIFT_VERSION = 5.0` — Swift 6
language mode would require real concurrency annotation work around the C
event-tap callback and the `Timer` closures.

## Architecture

The app is split into small files, each holding one focused type.

### Files (all under `Sources/KeyCounter/`)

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
- **Code signing identity**: `make signing-identity` creates a persistent
  self-signed cert. Without it, TCC re-prompts after every rebuild because
  the ad-hoc signature changes. TCC also keys off the bundle path, so a build
  in `build/Debug` and a copy in `/Applications` are granted separately —
  don't change `PRODUCT_BUNDLE_IDENTIFIER` (`com.keycounter.app`) unless you
  want to re-grant everything.
- **NSSupportsSuddenTermination is false** in `Info.plist` on purpose: sudden
  termination would skip `applicationWillTerminate`, dropping up to a minute
  of unsaved counters.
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
