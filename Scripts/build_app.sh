#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="${ROOT_DIR}/build/Finch.app"
CONTENTS_DIR="${APP_DIR}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
ENTITLEMENTS="${ROOT_DIR}/Packaging/Finch.entitlements"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
APP_VERSION="${APP_VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

echo "[1/4] Building Finch release binary via CommandLineTools..."
DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release --package-path "${ROOT_DIR}" < /dev/null

echo "[2/4] Packaging Finch.app bundle (v${APP_VERSION})..."
rm -rf "${APP_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${ROOT_DIR}/.build/release/Finch" "${MACOS_DIR}/Finch"
chmod +x "${MACOS_DIR}/Finch"

if [[ -f "${ROOT_DIR}/Scripts/finch-hook.sh" ]]; then
  cp "${ROOT_DIR}/Scripts/finch-hook.sh" "${RESOURCES_DIR}/finch-hook.sh"
  chmod +x "${RESOURCES_DIR}/finch-hook.sh"
fi

if [[ -f "${ROOT_DIR}/Packaging/AppIcon.icns" ]]; then
  cp "${ROOT_DIR}/Packaging/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
fi

cat > "${CONTENTS_DIR}/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>Finch</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.finch.dynamicisland</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Finch</string>
    <key>CFBundleDisplayName</key>
    <string>Finch</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
    <key>LSMinimumSystemVersion</key>
    <string>27.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 Finch. All rights reserved.</string>
    <key>NSCalendarsFullAccessUsageDescription</key>
    <string>Finch 需要读取你的系统日历以在灵动岛展示即将开始的会议并提供一键入会按钮。</string>
    <key>NSRemindersFullAccessUsageDescription</key>
    <string>Finch 需要读取你的提醒事项以在工作台同步待办清单。</string>
    <key>NSCameraUsageDescription</key>
    <string>Finch 需要使用前置摄像头提供灵动岛镜像（Mirror）功能，离开该页面会自动关闭镜头。</string>
    <key>NSMicrophoneUsageDescription</key>
    <string>Finch 仅在提词器开启“语音跟随”时读取麦克风音量用于自动调节字幕滚动速度。</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>Finch 需要与 Apple Music 或 Spotify 通信以同步播放状态、音量与封面，并调节系统音量。</string>
</dict>
</plist>
PLIST

echo "[3/4] Signing Finch.app (identity: ${SIGN_IDENTITY})..."
if [[ "${SIGN_IDENTITY}" == "-" ]]; then
  codesign --force --deep --sign - "${APP_DIR}"
else
  # Standard Developer ID Hardened Runtime signing (inside-out, no --deep per Apple TN2206)
  if [[ -f "${RESOURCES_DIR}/finch-hook.sh" ]]; then
    codesign --force --timestamp --sign "${SIGN_IDENTITY}" "${RESOURCES_DIR}/finch-hook.sh"
  fi
  codesign --force --options runtime --timestamp \
    --entitlements "${ENTITLEMENTS}" \
    --sign "${SIGN_IDENTITY}" \
    "${APP_DIR}"
fi

echo "[4/4] Verifying code signature..."
codesign --verify --deep --strict --verbose=2 "${APP_DIR}"

echo "Done: ${APP_DIR}"
