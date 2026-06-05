#!/bin/bash
set -e

# Detect computer name for naming the bundle and ad-hoc signing
COMPUTER_NAME=$(scutil --get LocalHostName 2>/dev/null || hostname -s || echo "mac")
# Convert to lowercase and strip whitespace
COMPUTER_NAME=$(echo "$COMPUTER_NAME" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
APP_NAME="LetterLauncher-${COMPUTER_NAME}.app"

echo "============================================="
echo "Building LetterLauncher for macOS"
echo "Computer name: $COMPUTER_NAME"
echo "App bundle:    $APP_NAME"
echo "============================================="

# Setup temporary build directory
BUILD_DIR="/tmp/LetterLauncherBuild"
echo "Cleaning build cache at $BUILD_DIR..."
rm -rf "$BUILD_DIR"

# Compile Swift package in release mode
echo "Compiling target..."
swift build -c release --build-path "$BUILD_DIR"

# Assemble the App Bundle structure
echo "Assembling $APP_NAME..."
rm -rf "$APP_NAME"
mkdir -p "$APP_NAME/Contents/MacOS"
mkdir -p "$APP_NAME/Contents/Resources"

# Copy binary to MacOS folder
cp "$BUILD_DIR/release/LetterLauncher" "$APP_NAME/Contents/MacOS/LetterLauncher"

# Copy App Icon if available
if [ -f "Resources/AppIcon.icns" ]; then
    cp "Resources/AppIcon.icns" "$APP_NAME/Contents/Resources/AppIcon.icns"
    echo "Added App Icon to bundle."
else
    echo "Warning: Resources/AppIcon.icns not found, skipping icon."
fi

# Create Info.plist
cat << 'EOF' > "$APP_NAME/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>LetterLauncher</string>
    <key>CFBundleIdentifier</key>
    <string>com.example.LetterLauncher</string>
    <key>CFBundleName</key>
    <string>LetterLauncher</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

# Sign the app locally (ad-hoc signing) so it can run on this computer
echo "Signing the app bundle..."
codesign --force --deep --sign - "$APP_NAME"

echo "============================================="
echo "Success! Created: $APP_NAME"
echo "You can move it to your /Applications folder"
echo "============================================="
