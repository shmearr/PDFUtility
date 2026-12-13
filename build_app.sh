#!/bin/zsh
cd "$(dirname "$0")"

APP_NAME="PDF Utility"
APP_BUNDLE="${APP_NAME}.app"
MACOS_DIR="${APP_BUNDLE}/Contents/MacOS"
RESOURCES_DIR="${APP_BUNDLE}/Contents/Resources"

echo "Creating App Bundle Structure..."
mkdir -p "${MACOS_DIR}"
mkdir -p "${RESOURCES_DIR}"
mkdir -p .swift-module-cache

echo "Creating Info.plist..."
cat <<EOF > "${APP_BUNDLE}/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>PDFUtility</string>
    <key>CFBundleIdentifier</key>
    <string>com.example.PDFUtility</string>
    <key>CFBundleName</key>
    <string>PDF Utility</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.3</string>
    <key>LSMinimumSystemVersion</key>
    <string>10.15</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "Compiling Swift files into the App Bundle..."
CLANG_MODULE_CACHE_PATH="$PWD/.swift-module-cache" swiftc *.swift -o "${MACOS_DIR}/PDFUtility"

echo "✅ App bundle created successfully at ${APP_BUNDLE}"
echo "You can now double-click '${APP_BUNDLE}' in Finder to launch it."
