#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${ROOT_DIR}/Scripts/build_profile.sh"
APP_DIR="${APP_OUTPUT_DIR:-${ROOT_DIR}/build/Finch.app}"
CONTENTS_DIR="${APP_DIR}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
ENTITLEMENTS="${ROOT_DIR}/Packaging/Finch.entitlements"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
SWIFT_BIN="${SWIFT_BIN:-swift}"
SWIFT_BUILD_DIR="${ROOT_DIR}/.build/${FINCH_DEPLOYMENT}"
AGENT_SUBSCRIPTION_PUBLIC_KEY="${FINCH_AGENT_SUBSCRIPTION_PUBLIC_KEY:-}"

if [[ -n "${AGENT_SUBSCRIPTION_PUBLIC_KEY}" && ! "${AGENT_SUBSCRIPTION_PUBLIC_KEY}" =~ ^[A-Za-z0-9+/]{43}=$ ]]; then
  echo "FINCH_AGENT_SUBSCRIPTION_PUBLIC_KEY must be the base64-encoded 32-byte Ed25519 public key." >&2
  exit 1
fi

echo "[1/4] Building Finch for Apple Silicon (macOS ${MIN_MACOS}+) with the selected Xcode toolchain..."
"${SWIFT_BIN}" build -c release --arch arm64 --package-path "${ROOT_DIR}" --scratch-path "${SWIFT_BUILD_DIR}"
BIN_DIR="$("${SWIFT_BIN}" build -c release --arch arm64 --package-path "${ROOT_DIR}" --scratch-path "${SWIFT_BUILD_DIR}" --show-bin-path)"
FINCH_KIT_RESOURCES="${BIN_DIR}/Finch_FinchKit.bundle"
if [[ ! -d "${FINCH_KIT_RESOURCES}" ]]; then
  echo "FinchKit resources were not built: ${FINCH_KIT_RESOURCES}" >&2
  exit 1
fi

echo "[2/4] Packaging Finch.app bundle (v${APP_VERSION})..."
rm -rf "${APP_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}" "${RESOURCES_DIR}/en.lproj" "${RESOURCES_DIR}/zh-Hans.lproj" "${RESOURCES_DIR}/zh-Hant.lproj" "${RESOURCES_DIR}/ja.lproj"

cp "${BIN_DIR}/Finch" "${MACOS_DIR}/Finch"
chmod +x "${MACOS_DIR}/Finch"
ditto "${FINCH_KIT_RESOURCES}" "${RESOURCES_DIR}/Finch_FinchKit.bundle"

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
    <string>zh-Hans</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>zh-Hans</string>
        <string>zh-Hant</string>
        <string>ja</string>
    </array>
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
    <string>${MIN_MACOS}</string>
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
    <key>NSDownloadsFolderUsageDescription</key>
    <string>Finch 在你询问文件夹里有什么时，在本机列出其中的项目。</string>
    <key>NSDesktopFolderUsageDescription</key>
    <string>Finch 在你询问文件夹里有什么时，在本机列出其中的项目。</string>
    <key>NSDocumentsFolderUsageDescription</key>
    <string>Finch 在你询问文件夹里有什么时，在本机列出其中的项目。</string>
</dict>
</plist>
PLIST

if [[ -n "${AGENT_SUBSCRIPTION_PUBLIC_KEY}" ]]; then
  /usr/libexec/PlistBuddy -c "Add :FinchAgentSubscriptionPublicKey string ${AGENT_SUBSCRIPTION_PUBLIC_KEY}" \
    "${CONTENTS_DIR}/Info.plist"
fi

cat > "${RESOURCES_DIR}/zh-Hans.lproj/InfoPlist.strings" << 'STRINGS'
"NSCalendarsFullAccessUsageDescription" = "Finch 需要读取你的系统日历以在灵动岛展示即将开始的会议并提供一键入会按钮。";
"NSRemindersFullAccessUsageDescription" = "Finch 需要读取你的提醒事项以在工作台同步待办清单。";
"NSCameraUsageDescription" = "Finch 需要使用前置摄像头提供灵动岛镜像（Mirror）功能，离开该页面会自动关闭镜头。";
"NSMicrophoneUsageDescription" = "Finch 仅在提词器开启“语音跟随”时读取麦克风音量用于自动调节字幕滚动速度。";
"NSAppleEventsUsageDescription" = "Finch 需要与 Apple Music 或 Spotify 通信以同步播放状态、音量与封面，并调节系统音量。";
"NSDownloadsFolderUsageDescription" = "Finch 在你询问文件夹里有什么时，在本机列出其中的项目。";
"NSDesktopFolderUsageDescription" = "Finch 在你询问文件夹里有什么时，在本机列出其中的项目。";
"NSDocumentsFolderUsageDescription" = "Finch 在你询问文件夹里有什么时，在本机列出其中的项目。";
STRINGS

cat > "${RESOURCES_DIR}/zh-Hant.lproj/InfoPlist.strings" << 'STRINGS'
"NSCalendarsFullAccessUsageDescription" = "Finch 需要讀取你的系統行事曆以在靈動島展示即將開始的會議並提供一鍵入會按鈕。";
"NSRemindersFullAccessUsageDescription" = "Finch 需要讀取你的提醒事項以在工作台同步待辦清單。";
"NSCameraUsageDescription" = "Finch 需要使用前鏡頭提供靈動島鏡像（Mirror）功能，離開該頁面會自動關閉鏡頭。";
"NSMicrophoneUsageDescription" = "Finch 僅在提詞機開啟「語音跟隨」時讀取麥克風音量用於自動調節字幕捲動速度。";
"NSAppleEventsUsageDescription" = "Finch 需要與 Apple Music 或 Spotify 通訊以同步播放狀態、音量與封面，並調節系統音量。";
"NSDownloadsFolderUsageDescription" = "Finch 在你詢問資料夾中有什麼時，在本機列出其中的項目。";
"NSDesktopFolderUsageDescription" = "Finch 在你詢問資料夾中有什麼時，在本機列出其中的項目。";
"NSDocumentsFolderUsageDescription" = "Finch 在你詢問資料夾中有什麼時，在本機列出其中的項目。";
STRINGS

cat > "${RESOURCES_DIR}/en.lproj/InfoPlist.strings" << 'STRINGS'
"NSCalendarsFullAccessUsageDescription" = "Finch reads your Calendar to display upcoming meetings and provide one-click join buttons in the Dynamic Island.";
"NSRemindersFullAccessUsageDescription" = "Finch reads your Reminders to sync your to-do list inside Finch.";
"NSCameraUsageDescription" = "Finch uses the front camera for the Mirror feature and stops immediately when you leave the tab.";
"NSMicrophoneUsageDescription" = "Finch listens to live microphone levels only when Voice Follow is enabled in the Prompter (never recorded).";
"NSAppleEventsUsageDescription" = "Finch communicates with Apple Music or Spotify to sync playback status, artwork, and volume sliders.";
"NSDownloadsFolderUsageDescription" = "Finch lists the folder’s items on this Mac when you ask what’s inside.";
"NSDesktopFolderUsageDescription" = "Finch lists the folder’s items on this Mac when you ask what’s inside.";
"NSDocumentsFolderUsageDescription" = "Finch lists the folder’s items on this Mac when you ask what’s inside.";
STRINGS

cat > "${RESOURCES_DIR}/ja.lproj/InfoPlist.strings" << 'STRINGS'
"NSCalendarsFullAccessUsageDescription" = "Finch は次の会議とワンクリック参加ボタンをアイランドに表示するためカレンダーを読み取ります。";
"NSRemindersFullAccessUsageDescription" = "Finch は ToDo リストを同期するためリマインダーを読み取ります。";
"NSCameraUsageDescription" = "Finch はミラー機能のためフロントカメラを使用し、ページを離れると直ちに停止します。";
"NSMicrophoneUsageDescription" = "Finch はプロンプターの音声追従が有効な間のみ音量レベルを解析します（録音しません）。";
"NSAppleEventsUsageDescription" = "Finch は再生状態・アートワーク・音量を連携するため Apple Music または Spotify と通信します。";
"NSDownloadsFolderUsageDescription" = "Finch はフォルダの中身を尋ねられたとき、この Mac で項目を一覧表示します。";
"NSDesktopFolderUsageDescription" = "Finch はフォルダの中身を尋ねられたとき、この Mac で項目を一覧表示します。";
"NSDocumentsFolderUsageDescription" = "Finch はフォルダの中身を尋ねられたとき、この Mac で項目を一覧表示します。";
STRINGS

xattr -cr "${APP_DIR}" 2>/dev/null || true
# FinderInfo can survive recursive clearing on the workspace volume.
xattr -d com.apple.FinderInfo "${APP_DIR}" 2>/dev/null || true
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

# Finder metadata can be reattached to the app or its resource bundle after signing.
# Remove it before strict verification; it is not part of the app's code signature.
xattr -rd com.apple.FinderInfo "${APP_DIR}" 2>/dev/null || true

echo "[4/4] Verifying code signature..."
codesign --verify --deep --strict --verbose=2 "${APP_DIR}"

echo "Done: ${APP_DIR}"
