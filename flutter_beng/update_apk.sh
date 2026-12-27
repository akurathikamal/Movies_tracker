#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# flutter beng — Safe In-Place APK Updater (Option 1)
# - Auto-bumps version in pubspec.yaml (e.g., 1.0.0+1 -> 1.0.1+2)
# - Keeps the exact same applicationId (com.kamal.flutter_beng) & debug key
#   so Android UPDATES the app in-place WITHOUT losing any existing data!
# - Reuses existing ~/development/flutter & ~/Android/Sdk (zero re-downloads)
# - Saves the new APK to ~/flutter-beng.apk and ~/Desktop/flutter-beng.apk
# ==============================================================================

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PUBSPEC="${APP_DIR}/pubspec.yaml"
FLUTTER_DIR="${HOME}/development/flutter"
ANDROID_SDK_DIR="${HOME}/Android/Sdk"
OUT_HOME="${HOME}/flutter-beng.apk"
OUT_DESKTOP="${HOME}/Desktop/flutter-beng.apk"

log() {
  printf '\n\033[1;33m[flutter beng update]\033[0m %s\n' "$1"
}

die() {
  printf '\n\033[1;31m[ERROR]\033[0m %s\n' "$1" >&2
  exit 1
}

[ -f "${PUBSPEC}" ] || die "pubspec.yaml not found at ${PUBSPEC}"

# Ensure Java, Flutter, and Android SDK are on PATH
if [ -z "${JAVA_HOME:-}" ]; then
  if [ -d "/usr/lib/jvm/java-17-openjdk-amd64" ]; then
    export JAVA_HOME="/usr/lib/jvm/java-17-openjdk-amd64"
  elif command -v javac >/dev/null 2>&1; then
    export JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")"
  fi
fi
[ -n "${JAVA_HOME:-}" ] && export PATH="${JAVA_HOME}/bin:${PATH}"

if ! command -v flutter >/dev/null 2>&1 && [ -x "${FLUTTER_DIR}/bin/flutter" ]; then
  export PATH="${FLUTTER_DIR}/bin:${PATH}"
fi
command -v flutter >/dev/null 2>&1 || die "Flutter not found. Run ./build_apk.sh first."

if [ -d "${ANDROID_SDK_DIR}" ]; then
  export ANDROID_HOME="${ANDROID_SDK_DIR}"
  export ANDROID_SDK_ROOT="${ANDROID_SDK_DIR}"
  export PATH="${ANDROID_SDK_DIR}/cmdline-tools/latest/bin:${ANDROID_SDK_DIR}/platform-tools:${PATH}"
fi

# Bump version patch & build number (X.Y.Z+N -> X.Y.(Z+1)+(N+1))
VERSION_LINE="$(grep -E '^version:[[:space:]]*[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+' "${PUBSPEC}" | head -n 1 || true)"
[ -n "${VERSION_LINE}" ] || die "Could not parse version: X.Y.Z+N in ${PUBSPEC}"

OLD_VER="$(echo "${VERSION_LINE}" | sed -E 's/^version:[[:space:]]*([^[:space:]]+).*/\1/')"
MAJOR="$(echo "${OLD_VER}" | cut -d'.' -f1)"
MINOR="$(echo "${OLD_VER}" | cut -d'.' -f2)"
PATCH_AND_BUILD="$(echo "${OLD_VER}" | cut -d'.' -f3)"
PATCH="$(echo "${PATCH_AND_BUILD}" | cut -d'+' -f1)"
BUILD="$(echo "${PATCH_AND_BUILD}" | cut -d'+' -f2)"

NEW_PATCH=$((PATCH + 1))
NEW_BUILD=$((BUILD + 1))
NEW_VER="${MAJOR}.${MINOR}.${NEW_PATCH}+${NEW_BUILD}"

if [ "${1:-}" = "--dry-run" ]; then
  log "Dry run: would bump ${OLD_VER} -> ${NEW_VER}"
  exit 0
fi

log "Bumping version in pubspec.yaml: ${OLD_VER} -> ${NEW_VER}"
sed -i -E "s/^version:[[:space:]]*${OLD_VER}/version: ${NEW_VER}/" "${PUBSPEC}"

cd "${APP_DIR}"

log "Fetching packages..."
flutter pub get

log "Running unit tests (including SQLite migration & dashboard stats)..."
flutter test

log "Building updated release APK (keeps same signing key for lossless update)..."
flutter build apk --release

BUILT_APK="${APP_DIR}/build/app/outputs/flutter-apk/app-release.apk"
[ -f "${BUILT_APK}" ] || die "Expected APK not found at ${BUILT_APK}"

cp -f "${BUILT_APK}" "${OUT_HOME}"
if [ -d "${HOME}/Desktop" ]; then
  cp -f "${BUILT_APK}" "${OUT_DESKTOP}"
fi

SIZE="$(du -h "${OUT_HOME}" | cut -f1)"
printf '\n\033[1;32mUPDATE READY!\033[0m flutter-beng.apk v%s (%s)\n' "${NEW_VER}" "${SIZE}"
printf 'Saved to:\n  - %s\n' "${OUT_HOME}"
[ -d "${HOME}/Desktop" ] && printf '  - %s\n' "${OUT_DESKTOP}"
printf '\n\033[1;33mIMPORTANT:\033[0m On your phone, DO NOT uninstall the old app.\n'
printf 'Just tap the new APK to UPDATE in-place — all your data & ticks will be kept!\n'
