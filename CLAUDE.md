# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

KeyCounter is a macOS system utility that monitors keyboard events globally using CGEvent tap API. It's a single-file Swift application that runs as a CLI tool and tracks keystroke frequency in real-time.

## Build & Development Commands

**Build the application:**
```bash
./build.sh
# or manually:
swiftc -o keycounter main.swift -framework Cocoa -framework ApplicationServices
```

**Run the application:**
```bash
./keycounter
```

**Note:** This is not a typical Xcode project - it's compiled directly with `swiftc` from a single Swift source file.

## Architecture

### Core Components

The application is structured as a single `KeyCounter` class in `main.swift` with these key responsibilities:

1. **Event Tap Setup** (`setupEventTap()`, lines 47-88)
   - Checks for Accessibility permissions using `AXIsProcessTrusted()`
   - Creates a `CGEvent.tapCreate()` at session level to intercept keyDown events
   - Uses Unmanaged pointers to pass the KeyCounter instance to the C callback
   - The event tap is passive - it monitors but doesn't modify events

2. **Event Handling** (`handleKeyEvent()`, lines 90-101)
   - Extracts keycode from CGEvent using `.keyboardEventKeycode` field
   - Maintains a dictionary of keycodes to counts
   - Provides live feedback every 100 keystrokes

3. **Key Mapping** (`keyCodeMap`, lines 11-30)
   - Static mapping from macOS keycodes (UInt16) to human-readable strings
   - Covers alphanumeric, function keys, modifiers, keypad, and arrow keys
   - Unknown keys fall back to "Unknown (keycode)" format

4. **Signal Handling** (`setupSignalHandlers()`, lines 103-109)
   - Intercepts SIGINT (Ctrl+C) to gracefully display statistics before exit
   - Uses a static `shared` reference to access instance from signal handler

5. **Statistics & Export** (`displayStatistics()`, `saveStatistics()`, lines 111-180)
   - Calculates duration, frequency, and percentages
   - Displays top 30 keys to terminal
   - Exports complete statistics to timestamped file: `keycounter_stats_YYYY-MM-DD_HH-MM-SS.txt`

### macOS-Specific Considerations

- **Accessibility Permissions:** The app will fail without them. On first run without permissions, it prompts the system dialog and exits.
- **RunLoop Dependency:** The app uses `CFRunLoopRun()` to keep the event tap active - this is blocking and runs until terminated.
- **Memory Management:** Uses Swift's `Unmanaged` to bridge between Swift object instances and C callbacks without ARC interference.

## Output Files

When stopped (Ctrl+C), the application generates:
- `keycounter_stats_YYYY-MM-DD_HH-MM-SS.txt` - Complete frequency breakdown with timestamps and percentages
