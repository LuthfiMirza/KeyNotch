#!/usr/bin/env bash
set -e

APP_NAME="KeyNotch"
BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
BINARY_PATH="${MACOS_DIR}/${APP_NAME}"

echo "=================================================="
echo "  🏝️  Building ${APP_NAME} (Zero-Xcode Swift CLI)"
echo "=================================================="

# 1. Clean & Prepare Bundle Structure
mkdir -p "${MACOS_DIR}"
mkdir -p "${RESOURCES_DIR}"
if [ -f "Resources/MediaBridge.swift" ]; then
    cp -f "Resources/MediaBridge.swift" "${RESOURCES_DIR}/MediaBridge.swift"
fi
for script in claude-status-hook.py claude-statusline.py; do
    if [ -f "Resources/${script}" ]; then
        cp -f "Resources/${script}" "${RESOURCES_DIR}/${script}"
    fi
done
if [ -f "Resources/keynotch-zsh-hook.zsh" ]; then
    cp -f "Resources/keynotch-zsh-hook.zsh" "${RESOURCES_DIR}/keynotch-zsh-hook.zsh"
fi

build_app_icon() (
    icon_work=$(mktemp -d "${BUILD_DIR}/app-icon.XXXXXX")
    trap 'rm -rf "${icon_work}"' EXIT
    iconset="${icon_work}/AppIcon.iconset"
    mkdir "${iconset}"
    swift Sources/BuildTools/AppIcon/main.swift "${icon_work}"
    for points in 16 32 128 256 512; do
        for scale in 1 2; do
            pixels=$((points * scale))
            # macOS artwork is 824/1024 of the canvas. Round to even pixels for equal padding.
            artwork=$(( (pixels * 824 + 1024) / 2048 * 2 ))
            source="icon"
            if [ "${pixels}" -le 64 ]; then source="icon-small"; fi
            suffix=""
            if [ "${scale}" -eq 2 ]; then suffix="@2x"; fi
            sips -z "${artwork}" "${artwork}" -p "${pixels}" "${pixels}" \
                "${icon_work}/${source}.png" --out "${iconset}/icon_${points}x${points}${suffix}.png" >/dev/null
        done
    done
    iconutil -c icns "${iconset}" -o "${RESOURCES_DIR}/AppIcon.icns"
)

echo "-> Generating AppIcon.icns..."
build_app_icon

# 2. Generate Info.plist
cat << 'EOF' > "${CONTENTS_DIR}/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>KeyNotch</string>
    <key>CFBundleIdentifier</key>
    <string>com.keynotch.app</string>
    <key>CFBundleName</key>
    <string>KeyNotch</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon.icns</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key>
        <true/>
    </dict>
    <key>NSLocationUsageDescription</key>
    <string>KeyNotch membaca kabupaten/kota Anda untuk memilih jadwal sholat.</string>
    <key>NSLocationWhenInUseUsageDescription</key>
    <string>KeyNotch membaca kabupaten/kota Anda untuk memilih jadwal sholat.</string>
    <key>NSCameraUsageDescription</key>
    <string>KeyNotch uses your camera for quick video call framing mirror preview.</string>
    <key>NSBluetoothAlwaysUsageDescription</key>
    <string>KeyNotch monitors Bluetooth peripheral status for the Control Center widget.</string>
    <key>NSCalendarsUsageDescription</key>
    <string>KeyNotch menampilkan agenda dan tombol gabung rapat dari Kalender.</string>
    <key>NSCalendarsFullAccessUsageDescription</key>
    <string>KeyNotch menampilkan agenda dan tombol gabung rapat dari Kalender.</string>
    <key>NSRemindersUsageDescription</key>
    <string>KeyNotch menampilkan, menyelesaikan, dan menambahkan pengingat saat fitur Pengingat Apple dinyalakan.</string>
    <key>NSRemindersFullAccessUsageDescription</key>
    <string>KeyNotch menampilkan, menyelesaikan, dan menambahkan pengingat saat fitur Pengingat Apple dinyalakan.</string>
</dict>
</plist>
EOF

# 3. Collect Swift Source Files
SWIFT_FILES=$(find Sources -type f -name "*.swift" ! -path "Sources/BuildTools/*" | sort)
COUNT=$(echo "${SWIFT_FILES}" | wc -l | tr -d ' ')
echo "-> Found ${COUNT} Swift source files in Sources/"

# Detect Architecture
ARCH=$(uname -m)
TARGET="${ARCH}-apple-macos12.0"
echo "-> Target Architecture: ${TARGET}"

# 4. Compile with swiftc (Optimized for size & dead-code stripped)
echo "-> Compiling native binary via swiftc with -Osize & -dead_strip..."
swiftc \
    -Osize \
    -target "${TARGET}" \
    -Xlinker -dead_strip \
    -framework Cocoa \
    -framework CoreLocation \
    -framework SwiftUI \
    -framework IOKit \
    -framework Carbon \
    -framework Vision \
    -framework CoreWLAN \
    -framework AudioToolbox \
    -framework AVFoundation \
    -framework IOBluetooth \
    -framework EventKit \
    -framework WebKit \
    -framework ServiceManagement \
    ${SWIFT_FILES} \
    -o "${BINARY_PATH}"

# 5. Strip local symbols & ad-hoc codesign
echo "-> Stripping local symbols for minimal footprint..."
strip -x "${BINARY_PATH}" 2>/dev/null || true

# A stable identity keeps Keychain "Always Allow" and privacy permissions across rebuilds.
# Uses KEYNOTCH_SIGN_ID, else the first Apple Development certificate, else ad-hoc.
SIGN_ID="${KEYNOTCH_SIGN_ID:-$(security find-identity -v -p codesigning 2>/dev/null | awk '/"Apple Development:/ {print $2; exit}')}"
if [ -n "${SIGN_ID}" ] && codesign --force --deep --sign "${SIGN_ID}" "${APP_BUNDLE}"; then
    echo "-> Signed with a stable developer identity"
else
    echo "-> Signing app bundle (ad-hoc)..."
    codesign --force --deep --sign - "${APP_BUNDLE}" 2>/dev/null || true
fi

BINARY_SIZE=$(du -h "${BINARY_PATH}" | cut -f1)
echo "✅ Build Successful!"
echo "   Binary Location : ${BINARY_PATH}"
echo "   Binary Footprint: ${BINARY_SIZE}"
echo "=================================================="

# 6. Sync to /Applications/KeyNotch.app (keeps Auto Start / Login Items always up to date)
INSTALLED_APP="/Applications/${APP_NAME}.app"
LAUNCH_TARGET="${APP_BUNDLE}"

if [ "$1" = "run" ]; then
    echo "-> Stopping previous instances of ${APP_NAME}..."
    pkill -x "${APP_NAME}" 2>/dev/null || true
    sleep 0.3
fi

if [ "$1" = "--no-install" ]; then
    echo "-> Local build only; skipping /Applications sync."
elif [ -w "/Applications" ] || [ -w "${INSTALLED_APP}" ]; then
    echo "-> Syncing to ${INSTALLED_APP}..."
    mkdir -p "${INSTALLED_APP}"
    rsync -a --delete "${APP_BUNDLE}/" "${INSTALLED_APP}/"
    touch "${INSTALLED_APP}"
    LAUNCH_TARGET="${INSTALLED_APP}"
    echo "✅ Synced to ${INSTALLED_APP}"
else
    echo "⚠️  Skipped syncing to ${INSTALLED_APP} (no write permission)"
fi

# 7. Run if requested
if [ "$1" = "run" ]; then
    echo "-> Launching ${LAUNCH_TARGET}..."
    open "${LAUNCH_TARGET}"
    echo "🏝️ KeyNotch is now active in your menu bar and top notch!"
fi
