#!/bin/bash
set -euo pipefail

APP_NAME="SnapLauncher"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$HERE"

APP_BUNDLE="$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"

echo "== Checking for swiftc =="
if ! command -v swiftc >/dev/null 2>&1; then
    echo "swiftc not found. Run 'xcode-select --install' in Terminal first, then re-run this script."
    exit 1
fi
swiftc --version

echo "== Cleaning previous build =="
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR"

echo "== Compiling =="
swiftc -parse-as-library -O \
    -framework AppKit \
    -framework SwiftUI \
    -framework AVFoundation \
    -framework Foundation \
    -framework CoreML \
    -framework SoundAnalysis \
    -framework UniformTypeIdentifiers \
    Sources/SnapLauncherApp.swift \
    Sources/AppDelegate.swift \
    Sources/AudioPermissionManager.swift \
    Sources/MicrophoneMonitor.swift \
    Sources/TrainingDataStore.swift \
    Sources/ClipRecorder.swift \
    Sources/TrainingWindowController.swift \
    Sources/SnapDetector.swift \
    Sources/AppSettings.swift \
    Sources/SettingsWindowController.swift \
    -o "$MACOS_DIR/$APP_NAME"

echo "== Adding Info.plist =="
cp Info.plist "$CONTENTS/Info.plist"

echo "== Ad-hoc code signing =="
codesign --force --deep --sign - "$APP_BUNDLE"

echo "== Done =="
echo "Built: $HERE/$APP_BUNDLE"
echo "Launch it with: open \"$APP_BUNDLE\""
