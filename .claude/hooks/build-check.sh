#!/bin/bash
# Stop hook - runs xcodebuild to catch compilation errors

set -e

echo "🔨 Running build verification..."

# Find first available iOS simulator
SIMULATOR=$(xcrun simctl list devices available | grep -E "iPhone.*\(" | head -1 | sed 's/.*(\([^)]*\)).*/\1/')

if [ -n "$SIMULATOR" ]; then
    BUILD_OUTPUT=$(xcodebuild -project ohana-note.xcodeproj -scheme ohana-note \
        -destination "platform=iOS Simulator,id=$SIMULATOR" \
        -quiet build 2>&1)
    BUILD_RESULT=$?

    if [ $BUILD_RESULT -eq 0 ]; then
        echo "✅ Build succeeded"
    else
        echo "❌ Build failed!"
        echo ""
        echo "$BUILD_OUTPUT" | grep -E "error:" | head -20
        echo ""
        exit 1
    fi
else
    echo "⚠️  No iOS Simulator found. Skipping build check."
fi
