#!/usr/bin/env bash
# Manages the Samsung Galaxy Tab S8+ ARM64 AVD (2800x1752) and builds/installs/launches Bluey Holiday Adventure.
# Usage: ./scripts/tab-s8-emulator.sh <create|launch|build|run|all>
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AVD_NAME="${AVD_NAME:-Bluey_Tab_S8_Plus}"
SYSTEM_IMAGE="system-images;android-36-ext18;google_apis;arm64-v8a"
DEFAULT_API_BASE_URL="https://143.47.116.241.nip.io"
PACKAGE_NAME="com.keyvansilverio.blueyholiday"
ACTIVITY_NAME="com.godot.game.GodotAppLauncher"
APK_PATH="${ROOT_DIR}/build/bluey-holiday-adventure-debug.apk"
AVD_DIR="${HOME}/.android/avd/${AVD_NAME}.avd"
CONFIG_INI="${AVD_DIR}/config.ini"

SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-${HOME}/Library/Android/sdk}}"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
JAVA_HOME_DIR="${JAVA_HOME:-/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home}"

resolve_sdk_bin() {
  local tool="$1"
  local candidate
  for candidate in \
    "${SDK_ROOT}/cmdline-tools/latest/bin/${tool}" \
    "${SDK_ROOT}/platform-tools/${tool}" \
    "${SDK_ROOT}/emulator/${tool}" \
    "${SDK_ROOT}"/cmdline-tools/*/bin/"${tool}"; do
    if [[ -x "$candidate" ]]; then
      echo "$candidate"
      return 0
    fi
  done
  if command -v "$tool" >/dev/null 2>&1; then
    command -v "$tool"
    return 0
  fi
  echo "Error: Android SDK tool '${tool}' not found under ${SDK_ROOT}." >&2
  return 1
}

upsert_ini_key() {
  local file="$1"
  local key="$2"
  local value="$3"
  local tmp_file
  tmp_file="$(mktemp)"
  awk -v k="$key" -v v="$value" '
    BEGIN { found = 0 }
    index($0, k "=") == 1 {
      if (!found) {
        print k "=" v
        found = 1
      }
      next
    }
    { print }
    END {
      if (!found) {
        print k "=" v
      }
    }
  ' "$file" > "$tmp_file"
  mv "$tmp_file" "$file"
}

find_tablet_device() {
  local avdmanager_bin="$1"
  local devices_output
  devices_output="$("$avdmanager_bin" list device)"

  local candidate
  for candidate in "pixel_tablet" "medium_tablet" "small_tablet"; do
    if grep -q "\"${candidate}\"" <<<"$devices_output"; then
      echo "$candidate"
      return 0
    fi
  done

  echo "Error: no known tablet device profile found in 'avdmanager list device'." >&2
  return 1
}

detect_booted_emulator() {
  local adb_bin="$1"
  local serial avd_found
  while IFS= read -r serial; do
    [[ -z "$serial" ]] && continue
    avd_found="$("$adb_bin" -s "$serial" emu avd name 2>/dev/null | head -n 1 | tr -d '\r' || true)"
    if [[ "$avd_found" == "$AVD_NAME" ]]; then
      echo "$serial"
      return 0
    fi
  done < <("$adb_bin" devices | awk '/^emulator-[0-9]+[[:space:]]+device$/ { print $1 }')

  "$adb_bin" devices | awk '/^emulator-[0-9]+[[:space:]]+device$/ { print $1; exit }'
}

cmd_create() {
  local avdmanager_bin sdkmanager_bin tablet_device system_img_dir
  avdmanager_bin="$(resolve_sdk_bin avdmanager)"
  sdkmanager_bin="$(resolve_sdk_bin sdkmanager)"

  system_img_dir="${SDK_ROOT}/system-images/android-36-ext18/google_apis/arm64-v8a"
  if [[ ! -d "$system_img_dir" ]]; then
    echo "==> Downloading system image ${SYSTEM_IMAGE}..."
    yes | "$sdkmanager_bin" "$SYSTEM_IMAGE" >/dev/null
  else
    echo "==> System image already installed: ${SYSTEM_IMAGE}"
  fi

  tablet_device="$(find_tablet_device "$avdmanager_bin")"
  echo "==> Creating/updating AVD ${AVD_NAME} (base profile: ${tablet_device})..."
  printf 'no\n' | "$avdmanager_bin" create avd \
    -n "$AVD_NAME" \
    -k "$SYSTEM_IMAGE" \
    -d "$tablet_device" \
    --force >/dev/null

  if [[ ! -f "$CONFIG_INI" ]]; then
    echo "Error: config.ini not found at ${CONFIG_INI}." >&2
    exit 1
  fi

  upsert_ini_key "$CONFIG_INI" "hw.lcd.width" "2800"
  upsert_ini_key "$CONFIG_INI" "hw.lcd.height" "1752"
  upsert_ini_key "$CONFIG_INI" "hw.lcd.density" "340"
  upsert_ini_key "$CONFIG_INI" "hw.initialOrientation" "landscape"
  upsert_ini_key "$CONFIG_INI" "hw.ramSize" "4096"
  upsert_ini_key "$CONFIG_INI" "hw.keyboard" "yes"
  upsert_ini_key "$CONFIG_INI" "hw.gpu.enabled" "yes"
  upsert_ini_key "$CONFIG_INI" "hw.gpu.mode" "host"
  upsert_ini_key "$CONFIG_INI" "avd.ini.displayname" "Bluey Tab S8+"

  echo "==> AVD ${AVD_NAME} configured at ${CONFIG_INI} (2800x1752 @ 340dpi, landscape, 4096MB RAM)."
}

cmd_launch() {
  local adb_bin emulator_bin serial boot_completed elapsed
  adb_bin="$(resolve_sdk_bin adb)"
  emulator_bin="$(resolve_sdk_bin emulator)"

  serial="$(detect_booted_emulator "$adb_bin" || true)"
  if [[ -z "$serial" ]]; then
    echo "==> Launching emulator ${AVD_NAME}..."
    if command -v flutter >/dev/null 2>&1 && flutter emulators --launch "$AVD_NAME" >/dev/null 2>&1; then
      true
    else
      nohup "$emulator_bin" -avd "$AVD_NAME" >/dev/null 2>&1 &
    fi
  else
    echo "==> Emulator ${AVD_NAME} already active at ${serial}."
  fi

  echo "==> Waiting for ADB device..."
  "$adb_bin" wait-for-device

  elapsed=0
  while [[ -z "$serial" ]] && [[ "$elapsed" -lt 120 ]]; do
    serial="$(detect_booted_emulator "$adb_bin" || true)"
    if [[ -n "$serial" ]]; then
      break
    fi
    sleep 2
    elapsed=$((elapsed + 2))
  done

  if [[ -z "$serial" ]]; then
    echo "Error: no emulator-55xx serial detected after wait-for-device." >&2
    exit 1
  fi

  echo "==> Waiting for Android boot completion on ${serial}..."
  elapsed=0
  while [[ "$elapsed" -lt 180 ]]; do
    boot_completed="$("$adb_bin" -s "$serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
    if [[ "$boot_completed" == "1" ]] && "$adb_bin" -s "$serial" shell pm path android >/dev/null 2>&1; then
      echo "==> Emulator ready: ${serial}"
      echo "${serial}"
      return 0
    fi
    sleep 2
    elapsed=$((elapsed + 2))
  done

  echo "Error: timed out waiting for sys.boot_completed=1 on ${serial}." >&2
  exit 1
}

cmd_build() {
  if [[ ! -x "$GODOT_BIN" ]]; then
    echo "Error: Godot 4 binary not found at ${GODOT_BIN}." >&2
    exit 1
  fi
  mkdir -p "${ROOT_DIR}/build"
  echo "==> Exporting signed Android ARM64 APK to ${APK_PATH}..."
  ANDROID_HOME="$SDK_ROOT" \
  ANDROID_SDK_ROOT="$SDK_ROOT" \
  JAVA_HOME="$JAVA_HOME_DIR" \
  "$GODOT_BIN" --headless --path "${ROOT_DIR}/game" --export-debug "Android" "$APK_PATH"
  echo "==> APK ready: ${APK_PATH}"
}

cmd_run() {
  local adb_bin serial
  adb_bin="$(resolve_sdk_bin adb)"
  serial="$(detect_booted_emulator "$adb_bin" || true)"
  if [[ -z "$serial" ]]; then
    echo "Error: no booted emulator found. Run './scripts/tab-s8-emulator.sh launch' first." >&2
    exit 1
  fi

  if [[ ! -f "$APK_PATH" ]]; then
    cmd_build
  fi

  echo "==> Installing ${APK_PATH} on ${serial}..."
  "$adb_bin" -s "$serial" install -r "$APK_PATH"

  echo "==> Launching ${PACKAGE_NAME}/${ACTIVITY_NAME} on ${serial}..."
  "$adb_bin" -s "$serial" shell am start -W -n "${PACKAGE_NAME}/${ACTIVITY_NAME}"

  echo "==> Launched ${PACKAGE_NAME} on ${serial} (DEFAULT_API_BASE_URL=${DEFAULT_API_BASE_URL})."
}

usage() {
  cat <<'EOF'
Usage: ./scripts/tab-s8-emulator.sh <subcommand>

Subcommands:
  create   Create/update the Bluey_Tab_S8_Plus ARM64 AVD (2800x1752, 340dpi, landscape)
  launch   Launch the emulator, wait for full boot, and print serial (emulator-55xx)
  build    Export signed Android ARM64 APK using Godot 4.7.2 headless
  run      Install APK (building if missing) and launch on booted emulator
  all      Run create + launch + run in sequence
EOF
}

main() {
  local subcommand="${1:-}"
  case "$subcommand" in
    create)
      cmd_create
      ;;
    launch)
      cmd_launch
      ;;
    build)
      cmd_build
      ;;
    run)
      cmd_run
      ;;
    all)
      cmd_create
      cmd_launch
      cmd_run
      ;;
    *)
      usage
      exit 1
      ;;
  esac
}

main "$@"
