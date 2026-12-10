#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-0.3.0-beta}"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/Seeker.app"
ZIP_PATH="$DIST_DIR/Seeker-v${VERSION}-macOS-arm64.zip"

cd "$ROOT_DIR"

# Auto-select MacOSX26.5.sdk if CLT MacOSX27.sdk lacks SwiftUIMacros
if [[ -z "${SDKROOT:-}" && -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" && ! -d "/Applications/Xcode.app" ]]; then
  export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
fi

# Generate icons if Assets/Seeker.icns doesn't exist
if [[ ! -f "$ROOT_DIR/Assets/Seeker.icns" ]]; then
  echo "Generating Seeker app icons..."
  swift "$ROOT_DIR/Scripts/generate-icons.swift" "$ROOT_DIR/Assets"
  swift -e '
import Foundation
let png = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
var icns = Data()
icns.append(contentsOf: "icns".utf8)
let totalSize = UInt32(8 + 8 + png.count).bigEndian
withUnsafeBytes(of: totalSize) { icns.append(contentsOf: $0) }
icns.append(contentsOf: "ic10".utf8)
let chunkSize = UInt32(8 + png.count).bigEndian
withUnsafeBytes(of: chunkSize) { icns.append(contentsOf: $0) }
icns.append(png)
try icns.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
' "$ROOT_DIR/Assets/SeekerIcon-LensDark.png" "$ROOT_DIR/Assets/Seeker.icns"
fi

echo "Building Seeker (release)..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/Seeker"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "Error: release binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "Assembling $APP_DIR..."
rm -rf "$APP_DIR" "$ZIP_PATH"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources/Assets"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/Seeker"
cp "$ROOT_DIR/Assets/Seeker.icns" "$APP_DIR/Contents/Resources/Seeker.icns"
cp "$ROOT_DIR"/Assets/SeekerIcon*.png "$APP_DIR/Contents/Resources/Assets/"

cat > "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Seeker</string>
    <key>CFBundleIconFile</key>
    <string>Seeker</string>
    <key>CFBundleIdentifier</key>
    <string>com.mumeez.seeker</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Seeker</string>
    <key>CFBundleDisplayName</key>
    <string>Seeker</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>EPUB Publication</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>org.idpf.epub-container</string>
                <string>com.adobe.pdf</string>
            </array>
        </dict>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Markdown Document</string>
            <key>CFBundleTypeRole</key>
            <string>Editor</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>net.daringfireball.markdown</string>
                <string>public.plain-text</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
EOF

echo "Ad-hoc signing Seeker.app..."
codesign --force --deep --sign - "$APP_DIR"

echo "Zipping $ZIP_PATH..."
ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"

echo "Done! Built:"
echo "  App: $APP_DIR"
echo "  Zip: $ZIP_PATH"
