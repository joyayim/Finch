#!/usr/bin/env bash
# Shared configuration for the app bundle and release DMG.

export FINCH_DEPLOYMENT="${FINCH_DEPLOYMENT:-macos27}"
APP_VERSION="${APP_VERSION:-1.0.1}"
BUILD_NUMBER="${BUILD_NUMBER:-2}"

case "${FINCH_DEPLOYMENT}" in
  macos27)
    MIN_MACOS="27.0"
    DMG_SUFFIX="macOS27-arm64"
    ;;
  macos14)
    MIN_MACOS="14.0"
    DMG_SUFFIX="macOS14-compat-arm64"
    ;;
  *)
    echo "Unknown FINCH_DEPLOYMENT: ${FINCH_DEPLOYMENT} (use macos27 or macos14)" >&2
    exit 2
    ;;
esac
