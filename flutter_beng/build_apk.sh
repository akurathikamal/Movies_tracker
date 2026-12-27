#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# flutter beng — One-Shot Local Android APK Builder
# Installs JDK 17, Flutter stable, and Android SDK (if missing), builds the
# release APK with your local .env + Firebase config, and copies it to:
#   - ~/flutter-beng.apk
#   - ~/Desktop/flutter-beng.apk (if Desktop exists)
# ==============================================================================

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FLUTTER_DIR="${HOME}/development/flutter"
ANDROID_SDK_DIR="${HOME}/Android/Sdk"
CMDLINE_ZIP="/tmp/android-cmdline-tools.zip"
OUT_HOME="${HOME}/flutter-beng.apk"
OUT_DESKTOP="${HOME}/Desktop/flutter-beng.apk"

log() {
  printf '\n\033[1;33m[flutter beng]\033[0m %s\n' "$1"
}

die() {
  printf '\n\033[1;31m[ERROR]\033[0m %s\n' "$1" >&2
  exit 1
}

# 1. System prerequisites
log "Checking system prerequisites (OpenJDK 17, git, curl, unzip, sqlite)..."
if command -v apt-get >/dev/null 2>&1; then
  MISSING_PKGS=()
  command -v javac >/dev/null 2>&1 || MISSING_PKGS+=(openjdk-17-jdk)
  command -v git >/dev/null 2>&1 || MISSING_PKGS+=(git)
  command -v curl >/dev/null 2>&1 || MISSING_PKGS+=(curl)
  command -v unzip >/dev/null 2>&1 || MISSING_PKGS+=(unzip)
  command -v xz >/dev/null 2>&1 || MISSING_PKGS+=(xz-utils)
  if [ "${#MISSING_PKGS[@]}" -gt 0 ]; then
    log "Installing: ${MISSING_PKGS[*]} (sudo password may be requested)"
    sudo apt-get update
    sudo apt-get install -y "${MISSING_PKGS[@]}" libglu1-mesa libsqlite3-dev
  fi
fi

# Ensure JAVA_HOME points to JDK 17 if not already set
if [ -z "${JAVA_HOME:-}" ]; then
  if [ -d "/usr/lib/jvm/java-17-openjdk-amd64" ]; then
    export JAVA_HOME="/usr/lib/jvm/java-17-openjdk-amd64"
  elif command -v javac >/dev/null 2>&1; then
    export JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")"
  fi
fi
[ -n "${JAVA_HOME:-}" ] || die "Java JDK 17 not found. Please install openjdk-17-jdk and re-run."
export PATH="${JAVA_HOME}/bin:${PATH}"

# 2. Flutter SDK
if ! command -v flutter >/dev/null 2>&1; then
  if [ ! -x "${FLUTTER_DIR}/bin/flutter" ]; then
    log "Downloading Flutter stable SDK into ${FLUTTER_DIR}..."
    mkdir -p "$(dirname "${FLUTTER_DIR}")"
    git clone https://github.com/flutter/flutter.git -b stable --depth 1 "${FLUTTER_DIR}"
  fi
  export PATH="${FLUTTER_DIR}/bin:${PATH}"
fi
log "Using Flutter: $(command -v flutter)"
flutter --version

# 3. Android SDK & Command-Line Tools
export ANDROID_HOME="${ANDROID_SDK_DIR}"
export ANDROID_SDK_ROOT="${ANDROID_SDK_DIR}"
SDKMANAGER="${ANDROID_SDK_DIR}/cmdline-tools/latest/bin/sdkmanager"

if [ ! -x "${SDKMANAGER}" ]; then
  log "Downloading Android Command-Line Tools into ${ANDROID_SDK_DIR}..."
  mkdir -p "${ANDROID_SDK_DIR}/cmdline-tools"
  curl -fsSL -o "${CMDLINE_ZIP}" \
    "https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
  rm -rf "${ANDROID_SDK_DIR}/cmdline-tools/tmp_extract"
  mkdir -p "${ANDROID_SDK_DIR}/cmdline-tools/tmp_extract"
  unzip -q "${CMDLINE_ZIP}" -d "${ANDROID_SDK_DIR}/cmdline-tools/tmp_extract"
  rm -rf "${ANDROID_SDK_DIR}/cmdline-tools/latest"
  mv "${ANDROID_SDK_DIR}/cmdline-tools/tmp_extract/cmdline-tools" "${ANDROID_SDK_DIR}/cmdline-tools/latest"
  rm -rf "${ANDROID_SDK_DIR}/cmdline-tools/tmp_extract" "${CMDLINE_ZIP}"
fi

export PATH="${ANDROID_SDK_DIR}/cmdline-tools/latest/bin:${ANDROID_SDK_DIR}/platform-tools:${PATH}"

log "Installing Android platform-tools, android-35, and build-tools;35.0.0..."
yes | "${SDKMANAGER}" --licenses >/dev/null 2>&1 || true
"${SDKMANAGER}" "platform-tools" "platforms;android-35" "platforms;android-36" "build-tools;35.0.0" "build-tools;36.0.0"

flutter config --android-sdk "${ANDROID_SDK_DIR}" >/dev/null
yes | flutter doctor --android-licenses >/dev/null 2>&1 || true

# 4. Generate platform scaffolding (preserving our custom manifests & code)
cd "${APP_DIR}"
[ -f ".env" ] || die "Missing ${APP_DIR}/.env (Firebase config)."

BACKUP_TMP="$(mktemp -d)"
trap 'rm -rf "${BACKUP_TMP}"' EXIT
[ -f "android/app/src/main/AndroidManifest.xml" ] && cp "android/app/src/main/AndroidManifest.xml" "${BACKUP_TMP}/AndroidManifest.xml"
[ -f "ios/Runner/Info.plist" ] && cp "ios/Runner/Info.plist" "${BACKUP_TMP}/Info.plist"
[ -f "web/manifest.json" ] && cp "web/manifest.json" "${BACKUP_TMP}/manifest.json"

if [ ! -f "android/gradlew" ]; then
  log "Generating Flutter Android/project wrapper files..."
  flutter create . --project-name flutter_beng --org com.kamal --platforms=android
fi

# Restore custom display name ("flutter beng") & INTERNET permission
[ -f "${BACKUP_TMP}/AndroidManifest.xml" ] && cp "${BACKUP_TMP}/AndroidManifest.xml" "android/app/src/main/AndroidManifest.xml"
[ -f "${BACKUP_TMP}/Info.plist" ] && cp "${BACKUP_TMP}/Info.plist" "ios/Runner/Info.plist"
[ -f "${BACKUP_TMP}/manifest.json" ] && cp "${BACKUP_TMP}/manifest.json" "web/manifest.json"

# Ensure Android minSdk >= 23 (required by Firebase Auth & Cloud Firestore)
if [ -f "android/app/build.gradle.kts" ]; then
  sed -i 's/minSdk = flutter.minSdkVersion/minSdk = 23/g' "android/app/build.gradle.kts"
  sed -i 's/minSdk = 21/minSdk = 23/g' "android/app/build.gradle.kts"
elif [ -f "android/app/build.gradle" ]; then
  sed -i 's/minSdk flutter.minSdkVersion/minSdk 23/g' "android/app/build.gradle"
  sed -i 's/minSdkVersion flutter.minSdkVersion/minSdkVersion 23/g' "android/app/build.gradle"
  sed -i 's/minSdkVersion 21/minSdkVersion 23/g' "android/app/build.gradle"
fi

# 5. Fetch packages & build APK
log "Fetching Flutter dependencies..."
flutter pub get

log "Running unit tests (non-blocking if desktop sqlite lib missing)..."
flutter test || printf '\033[1;33m[WARN]\033[0m Some tests were skipped/failed; continuing to APK build.\n'

log "Building release APK (this takes 2-5 minutes on the first run)..."
flutter build apk --release

BUILT_APK="${APP_DIR}/build/app/outputs/flutter-apk/app-release.apk"
[ -f "${BUILT_APK}" ] || die "Expected APK not found at ${BUILT_APK}"

cp -f "${BUILT_APK}" "${OUT_HOME}"
log "Saved APK to: ${OUT_HOME}"

if [ -d "${HOME}/Desktop" ]; then
  cp -f "${BUILT_APK}" "${OUT_DESKTOP}"
  log "Also copied to: ${OUT_DESKTOP}"
fi

SIZE="$(du -h "${OUT_HOME}" | cut -f1)"
printf '\n\033[1;32mSUCCESS!\033[0m flutter-beng.apk (%s) is ready at:\n  %s\n' "${SIZE}" "${OUT_HOME}"
