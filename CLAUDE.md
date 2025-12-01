# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

KeyCounter is a macOS application that monitors keyboard events globally using CGEvent tap API. It's a single-file Swift application built as a proper macOS app bundle, featuring:
- Real-time visual keyboard heatmap display
- Global keystroke tracking with persistent storage
- Automatic data saving and statistics export

This is **not** a typical Xcode project - it's compiled directly with `swiftc` from a single Swift source file (`main.swift`).

## Build & Development Commands

**Build the application:**
```bash
./build.sh
```

This creates a `KeyCounter.app` bundle with:
- Compiled binary in `Contents/MacOS/`
- App icon (`AppIcon.icns`) in `Contents/Resources/`
- Info.plist metadata

**Generate/regenerate the app icon:**
```bash
./generate_icon.sh
```

Creates a retro keyboard-key styled icon using ImageMagick.

**Run the application:**
```bash
open KeyCounter.app
# or directly:
./KeyCounter.app/Contents/MacOS/keycounter
```

## Architecture

### Application Structure

The app uses macOS NSApplication architecture with two main classes:

1. **KeyboardView** (NSView subclass, lines 15-204)
   - Custom view that renders a visual keyboard layout
   - Implements heatmap visualization (white → red gradient based on key press frequency)
   - Layout defined by `KeyRect` structs with precise positioning for standard QWERTY layout
   - Updates in real-time via `updateCounts()` method

2. **KeyCounter** (NSApplicationDelegate, lines 206+)
   - Main application controller implementing NSApplicationDelegate and NSWindowDelegate
   - Manages all core functionality including event tap, persistence, and window management

### Core Subsystems

**Window Management** (`setupWindow()`)
- Creates 800x400 window with KeyboardView
- Window is closable but closing it terminates the app (via `windowWillClose()`)

**Event Tap System** (`setupEventTap()`)
- Checks for Accessibility permissions using `AXIsProcessTrusted()`
- Creates `CGEvent.tapCreate()` at session level for all keyDown and flagsChanged events
- Uses Unmanaged pointers to pass KeyCounter instance to C callback
- Events are monitored passively (not modified)

**Key Event Handling** (`handleKeyEvent()`)
- Processes both regular keys and modifier key state changes
- Maintains dictionary mapping UInt16 keycodes to counts
- Provides console feedback every 100 keystrokes

**Persistent Storage** (`atomicSaveCounters()`, `loadCounters()`)
- **Critical**: Uses `~/Library/Application Support/KeyCounter/` for all data files
- Auto-saves every 30 seconds via Timer
- Atomic write pattern: write to `.tmp` → rename to avoid corruption
- Stores: `totalKeys`, `startTime`, and `keyCounts` dictionary as JSON
- Migration function (`migrateOldDataIfNeeded()`) handles old working-directory data

**Statistics Export** (`saveStatistics()`)
- Triggered on app termination (Ctrl+C or window close)
- Saves timestamped report: `keycounter_stats_YYYY-MM-DD_HH-MM-SS.txt`
- Location: `~/Library/Application Support/KeyCounter/`

**Timer Management**
- `setupUpdateTimer()`: Updates keyboard heatmap view every 0.5 seconds
- `setupSaveTimer()`: Auto-saves counter state every 30 seconds

**Signal Handling** (`setupSignalHandlers()`)
- Intercepts SIGINT (Ctrl+C) for graceful shutdown
- Uses DispatchSource.makeSignalSource for signal handling

### macOS-Specific Considerations

- **App Bundle Structure**: The app runs as a proper `.app` bundle, meaning file I/O must use Application Support directory, not relative paths
- **Accessibility Permissions**: Required for CGEvent tap. App prompts on first run if missing
- **Icon Asset**: `AppIcon.icns` must be in `Contents/Resources/` and referenced in Info.plist
- **Run Loop**: Uses `NSApplication.shared.run()` instead of `CFRunLoopRun()`
- **Memory Management**: Uses Swift's `Unmanaged` to bridge between Swift objects and C callbacks without ARC interference

## Key Files

- **main.swift**: All application code (single file, ~620 lines)
- **Info.plist**: Bundle metadata including icon reference (`CFBundleIconFile`)
- **build.sh**: Creates app bundle structure and copies resources
- **generate_icon.sh**: Creates `AppIcon.icns` using ImageMagick
- **AppIcon.icns**: Application icon (182KB, includes all required sizes)

## Data Files (Runtime)

All files are stored in `~/Library/Application Support/KeyCounter/`:
- `keycounter_data.json`: Persistent counter state (auto-saved every 30s)
- `keycounter_stats_YYYY-MM-DD_HH-MM-SS.txt`: Timestamped statistics exports
