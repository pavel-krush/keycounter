#!/bin/bash

# KeyCounter Build Script

echo "========================================="
echo "  Building KeyCounter for macOS"
echo "========================================="

# Compile the Swift application
echo "Compiling Swift code..."
swiftc -o keycounter main.swift -framework Cocoa -framework ApplicationServices

if [ $? -eq 0 ]; then
    echo "✓ Build successful!"
    echo ""
    echo "To run the application:"
    echo "  ./keycounter"
    echo ""
    echo "Note: You'll need to grant Accessibility permissions"
    echo "when prompted, or manually in System Settings."
else
    echo "❌ Build failed!"
    exit 1
fi
