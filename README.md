# KeyCounter for macOS

A Swift-based macOS application that intercepts all keyboard events and calculates the frequency of each key press.

## Features

- **Global keyboard monitoring**: Captures all key presses system-wide
- **Real-time tracking**: Shows progress every 100 keys
- **Detailed statistics**: Displays key frequency with counts and percentages
- **Automatic export**: Saves statistics to timestamped file on exit
- **Common key mapping**: Readable names for all standard keys

## Requirements

- macOS 10.14 or later
- Xcode Command Line Tools (for Swift compiler)
- Accessibility permissions

## Installation

### 1. Install Xcode Command Line Tools (if not already installed)

```bash
xcode-select --install
```

### 2. Build the application

```bash
./build.sh
```

Or manually:

```bash
swiftc -o keycounter main.swift -framework Cocoa -framework ApplicationServices
```

## Usage

### Running the Application

```bash
./keycounter
```

### First Run - Granting Permissions

On first run, the app will detect if it lacks Accessibility permissions and will:
1. Show a warning message
2. Prompt macOS to show the permissions dialog
3. Exit (you'll need to restart after granting permissions)

**Manual Permission Setup:**
1. Open **System Settings**
2. Go to **Privacy & Security** > **Accessibility**
3. Click the lock to make changes
4. Add the Terminal app (or wherever you're running keycounter from)
5. Restart the application

### While Running

- The app runs in the foreground
- Shows a counter every 100 key presses
- Press **Ctrl+C** to stop and display statistics

### Output

When you stop the app (Ctrl+C), it will:
1. Display statistics in the terminal
2. Save a detailed report to `keycounter_stats_YYYY-MM-DD_HH-MM-SS.txt`

**Statistics include:**
- Total duration
- Total keys pressed
- Average keys per second
- Top 30 most frequently pressed keys
- Complete frequency breakdown (in saved file)

## Example Output

```
========================================
       KEYBOARD STATISTICS
========================================
Duration: 5m 23s
Total keys pressed: 1543
Average: 4.78 keys/second
Unique keys: 42
========================================

KEY FREQUENCY (Top 30):
----------------------------------------
Key                   Count  Percent
----------------------------------------
E                       245   15.88%
Space                   189   12.25%
T                       134    8.69%
A                       112    7.26%
...
```

## How It Works

The application uses macOS Core Graphics Event Tap API:
1. Creates a `CGEvent` tap at the session level
2. Intercepts `keyDown` events system-wide
3. Extracts the key code from each event
4. Maintains a count dictionary
5. Passes events through (transparent monitoring)

## Security & Privacy

- The app only **reads** keyboard events, it doesn't modify them
- All data stays local on your machine
- No network connections
- Statistics are saved to local text files only

## Troubleshooting

### "Failed to create event tap!"
- Ensure you've granted Accessibility permissions
- Try running from Terminal with proper permissions
- Check System Settings > Privacy & Security > Accessibility

### Events not being captured
- Verify the app appears in Accessibility settings
- Try removing and re-adding Terminal to Accessibility permissions
- Restart Terminal after granting permissions

## File Structure

```
keycounter/
├── main.swift        # Main application code
├── Info.plist        # Bundle information
├── build.sh          # Build script
└── README.md         # This file
```

## License

This is a utility application for personal use.
