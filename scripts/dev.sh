#!/usr/bin/env bash
# ==============================================================================
# Maczy Dev Runner
# Builds and launches Maczy as a proper macOS .app bundle with full bundle identity.
# ==============================================================================

set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> Building Maczy (Apple Silicon arm64)..."
swift build -c debug
BIN_DIR="$(swift build -c debug --show-bin-path)"
BINARY_PATH="$BIN_DIR/Maczy"
if [ ! -f "$BINARY_PATH" ]; then
    BINARY_PATH=".build/arm64-apple-macosx/debug/Maczy"
fi

APP_DIR=".build/Maczy.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BINARY_PATH" "$MACOS_DIR/Maczy"
rm -rf "$RESOURCES_DIR"/*.bundle
for bundle in "$BIN_DIR"/*.bundle; do
    if [ -d "$bundle" ]; then
        cp -R "$bundle" "$RESOURCES_DIR/"
    fi
done
if [ -f "apps/macos/MaczyApp/Resources/AppIcon.icns" ]; then
    cp "apps/macos/MaczyApp/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

cat << 'EOF' > "$CONTENTS_DIR/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Maczy</string>
    <key>CFBundleExecutable</key>
    <string>Maczy</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.maczy.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Maczy</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSScreenCaptureUsageDescription</key>
    <string>Maczy requires Screen Recording permission to capture screenshots and record screen video.</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>Maczy requires Microphone access to record system and voice audio during screen recordings.</string>
    <key>NSCameraUsageDescription</key>
    <string>Maczy requires Camera access for smart unlock feasibility checks.</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>Maczy requires Apple Events permission to interact with system windows.</string>
    <key>NSBluetoothAlwaysUsageDescription</key>
    <string>Maczy uses Bluetooth to observe connected AirPods and wireless devices for the Dynamic Notch.</string>
</dict>
</plist>
EOF

# Determine best signing identity (prefer Apple Development certificate if found)
SIGN_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | grep -o '\"Apple Development:.*\"' | head -n 1 | tr -d '"' || echo "")
if [ -z "$SIGN_IDENTITY" ]; then
    SIGN_IDENTITY="-"
    echo "==> Code signing with ad-hoc identity (-)"
else
    echo "==> Code signing with identity: $SIGN_IDENTITY"
fi

codesign -s "$SIGN_IDENTITY" -f --deep "$APP_DIR" > /dev/null 2>&1

USER_APPS="$HOME/Applications"
mkdir -p "$USER_APPS"
rm -rf "$USER_APPS/Maczy.app"
cp -R "$APP_DIR" "$USER_APPS/Maczy.app"
codesign -s "$SIGN_IDENTITY" -f --deep "$USER_APPS/Maczy.app" > /dev/null 2>&1

echo "==> Installed to $USER_APPS/Maczy.app and .build/Maczy.app"
echo "==> Launching $USER_APPS/Maczy.app..."
open "$USER_APPS/Maczy.app"
echo "==> Maczy is running!"
