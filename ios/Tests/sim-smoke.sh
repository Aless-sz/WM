#!/usr/bin/env bash
set -euo pipefail

app=${1:?Pass the path to the simulator-built WMAless.app}
extension="$app/PlugIns/WMKeyboardExtension.appex"
test -d "$extension"
cmp App/Fonts/inter_regular.ttf "$app/inter_regular.ttf"
cmp App/Fonts/manrope_bold.ttf "$app/manrope_bold.ttf"
cmp App/Fonts/WMFonts-OFL.txt "$app/WMFonts-OFL.txt"
cmp Keyboard/WMIcons-NOTICE.txt "$extension/WMIcons-NOTICE.txt"
cmp Keyboard/WMEmojiData.tsv "$extension/WMEmojiData.tsv"
cmp Keyboard/WMEmojiSearch.tsv "$extension/WMEmojiSearch.tsv"
cmp Keyboard/WMEmojiData-NOTICE.txt "$extension/WMEmojiData-NOTICE.txt"
test -s "$extension/Assets.car"
cmp ../app/src/main/assets/layouts/es_latam.wmlayout.json "$extension/es_latam.wmlayout.json"
cmp Engine/WM-MIT-NOTICE.txt "$extension/WM-MIT-NOTICE.txt"

python3 - "$app" "$extension" <<'PY'
from pathlib import Path
import plistlib
import sys

def info(folder):
    path = Path(folder)
    with (path / "Info.plist").open("rb") as file:
        data = plistlib.load(file)
    if not (path / data["CFBundleExecutable"]).is_file():
        sys.exit(f"Missing executable in {path}")
    return data

app, ext = map(info, sys.argv[1:])
nsext = ext["NSExtension"]
checks = {
    "app bundle identifier": app["CFBundleIdentifier"] == "com.aless.wm.ios",
    "extension bundle identifier": ext["CFBundleIdentifier"] == "com.aless.wm.ios.keyboard",
    "keyboard service": nsext["NSExtensionPointIdentifier"] == "com.apple.keyboard-service",
    "extension principal class": nsext["NSExtensionPrincipalClass"] == "WMKeyboardExtension.KeyboardViewController",
    "full access off": nsext["NSExtensionAttributes"]["RequestsOpenAccess"] is False,
}
for name, value in checks.items():
    print(f"{'PASS' if value else 'FAIL'}: {name}")
sys.exit(0 if all(checks.values()) else 1)
PY

# Use the latest available iOS runtime with an iPhone provisioned by this runner.
if [[ "${2:-}" == --rust ]]; then
  test -s "$extension/AOSP-NOTICE.txt"
  test -s "$extension/apache-2.0.txt"
  binary="$extension/WMKeyboardExtension"
  if [[ -f "$extension/WMKeyboardExtension.debug.dylib" ]]; then
    binary="$extension/WMKeyboardExtension.debug.dylib"
  fi
  if ! xcrun nm -gU "$binary" | grep -E '[[:space:]]_wm_ios_es_query$'; then
    echo "Missing Swift-to-Rust symbol in $binary" >&2
    exit 1
  fi
  echo "PASS: original corpus bridge symbol and attribution packaged"
fi

inventory=$(mktemp)
device=""
ephemeral=0
log_pid=""
sampler_pid=""
cleanup() {
  if [[ -n "$log_pid" ]]; then kill "$log_pid" 2>/dev/null || true; fi
  if [[ -n "$sampler_pid" ]]; then kill "$sampler_pid" 2>/dev/null || true; fi
  rm -f "$inventory"
  if [[ -n "$device" ]]; then
    xcrun simctl shutdown "$device" || true
    if [[ "$ephemeral" == 1 ]]; then xcrun simctl delete "$device" || true; fi
  fi
}
trap cleanup EXIT
xcrun simctl list --json > "$inventory"
if [[ "${WM_ACTIVATION_ONLY:-0}" == 1 ]]; then
  selection=$(python3 Tests/sim-device.py "$inventory" 'iPhone 14 Pro')
else
  selection=$(python3 Tests/sim-device.py "$inventory")
fi
IFS=$'\t' read -r device ephemeral <<< "$selection"
test -n "$device"
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
xcrun simctl ui "$device" appearance light
xcrun simctl install "$device" "$app"
xcrun simctl launch "$device" com.aless.wm.ios
echo 'PASS: containing app launched. Keyboard activation and typing are not exercised by this smoke test.'

if [[ "${WM_SAVE_EVIDENCE:-0}" == 1 && "${WM_ACTIVATION_ONLY:-0}" != 1 ]]; then
  # Fresh simulator, app home screen only, with no test or personal data typed.
  # Public Actions stores ciphertext in its log; no artifact storage.
  capture=$(mktemp -d)
  (
    trap 'rm -rf "$capture"' EXIT
    sleep 3
    xcrun simctl io "$device" screenshot "$capture/launch.png"
    echo "WM NATIVE SCREEN SIZE:"
    sips -g pixelWidth -g pixelHeight "$capture/launch.png"
    sips -Z 950 -s format jpeg -s formatOptions 70 "$capture/launch.png" --out "$capture/launch.jpg"
    openssl smime -encrypt -binary -aes-256-cbc -outform DER -in "$capture/launch.jpg" \
      -out "$capture/screen.der" Tests/WM-CI-evidence.pem
    base64 < "$capture/screen.der" | fold -w 120 | sed 's/^/WM_SCREEN_CHUNK /'
    echo 'PASS: encrypted simulator screenshot captured'
  )
fi

if [[ "${3:-}" == --ui-test ]]; then
  test_dir=$(mktemp -d)
  result="$test_dir/WMTests.xcresult"
  status=0
  selection_flag=-only-testing:WMAlessUITests
  execution_allowance=180
  if [[ "${WM_ACTIVATION_ONLY:-0}" == 1 ]]; then
    selection_flag=-only-testing:WMAlessUITests/WMKeyboardExtensionTests/test00ColdActivationAndTyping
    # On the standard Intel runner, cold Settings navigation exceeded 180 s
    # before the selector ran. Bound only this single diagnostic case separately.
    execution_allowance=720
    # Stream as the test runs so a GitHub timeout does not erase lifecycle evidence.
    predicate='subsystem == "com.aless.wm.ios.keyboard" OR ((process == "runningboardd" OR process == "SpringBoard" OR process == "keyboardservicesd") AND (eventMessage CONTAINS[c] "com.aless.wm.ios.keyboard" OR eventMessage CONTAINS[c] "WMKeyboardExtension")) OR ((process == "ReportCrash" OR process == "diagnosticd" OR process == "launchd_sim") AND eventMessage CONTAINS[c] "WMKeyboardExtension")'
    xcrun simctl spawn "$device" log stream --style compact --level info --predicate "$predicate" &
    log_pid=$!
    (
      prior=""
      while :; do
        samples=$(ps -ax -o pid=,rss=,comm= | awk '$3 ~ /WMKeyboardExtension\.appex\/WMKeyboardExtension$/ {print $1, $2}')
        if [[ "$samples" != "$prior" ]]; then
          if [[ -n "$samples" ]]; then
            while read -r pid rss; do printf 'WM PROCESS extension pid=%s rssKiB=%s\n' "$pid" "$rss"; done <<< "$samples"
          else
            echo 'WM PROCESS extension no longer observed'
          fi
          prior="$samples"
        fi
        sleep 2
      done
    ) &
    sampler_pid=$!
  fi
  skip_flags=()
  if [[ "${WM_ACTIVATION_ONLY:-0}" != 1 ]]; then
    skip_flags=(-skip-testing:WMAlessUITests/WMKeyboardExtensionTests/test00ColdActivationAndTyping)
  fi
  xcodebuild -project WMAless.xcodeproj -scheme WMAless \
    -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO \
    -testLanguage en -testRegion US -resultBundlePath "$result" \
    -test-timeouts-enabled YES -maximum-test-execution-time-allowance "$execution_allowance" \
    -derivedDataPath "${RUNNER_TEMP:-$PWD}/wm-ios-build" \
    CODE_SIGNING_ALLOWED=NO ARCHS="$(uname -m)" "$selection_flag" ${skip_flags[@]+"${skip_flags[@]}"} test || status=$?
  if [[ "$status" != 0 ]]; then
    # Diagnose extension launch/exit only. The fixtures type synthetic data.
    predicate='((process == "runningboardd" OR process == "SpringBoard" OR process == "keyboardservicesd") AND eventMessage CONTAINS[c] "com.aless.wm.ios.keyboard") OR (process == "ReportCrash" AND eventMessage CONTAINS[c] "WMKeyboardExtension")'
    xcrun simctl spawn "$device" log show --last 30m --style compact --predicate "$predicate" \
      | tail -n 60 || true
  fi
  if [[ "${WM_SAVE_EVIDENCE:-0}" == 1 && -d "$result" ]]; then
    attachments="$test_dir/attachments"
    if xcrun xcresulttool export attachments --path "$result" --output-path "$attachments"; then
      python3 - "$attachments" <<'PY' > "$test_dir/screens.tsv"
import json, pathlib, re, sys
directory = pathlib.Path(sys.argv[1])
manifest = directory / "manifest.json"
if not manifest.is_file(): sys.exit(0)
allowed = {"LIGHT", "SUGGESTION", "DARK", "URL", "EMOJI", "ICONS", "AUTOCORRECTION", "THEME", "LOCALE", "GLIDE", "ENGLISH", "SYMBOLS", "LETTERS", "TOOLBOX", "KSETTINGS", "ALTERNATES", "EMOJISEARCH", "ACTIVATIONSETTINGSFAIL", "ACTIVATIONREGISTERED", "ACTIVATIONBEFORE", "ACTIVATIONMENU", "ACTIVATIONFAILED", "ACTIVATIONREADY", "ACTIVATIONTYPED", "ACTIVATIONREOPEN"}
def items(obj):
    if isinstance(obj, list):
        for val in obj: yield from items(val)
    elif isinstance(obj, dict):
        yield obj
        for val in obj.values(): yield from items(val)
for entry in items(json.loads(manifest.read_text())):
    name = entry.get("suggestedHumanReadableName", "")
    match = re.search(r"WM_EVIDENCE_([A-Z]+)", name)
    filename = entry.get("exportedFileName")
    if not (match and match[1] in allowed and filename): continue
    path = (directory / filename).resolve()
    if path.parent == directory.resolve() and path.suffix.lower() in {".png",".jpg",".jpeg"} and path.is_file():
        print(match[1], path, sep="\t")
PY
      while IFS=$'\t' read -r label source; do
        sips -Z 1000 -s format jpeg -s formatOptions 75 "$source" --out "$test_dir/screen.jpg"
        openssl smime -encrypt -binary -aes-256-cbc -outform DER -in "$test_dir/screen.jpg" \
          -out "$test_dir/screen.der" Tests/WM-CI-evidence.pem
        base64 < "$test_dir/screen.der" | fold -w 100 | sed "s/^/WM_KEYBOARD_CHUNK $label /"
        echo "PASS: encrypted keyboard screenshot captured: $label"
      done < "$test_dir/screens.tsv"
    fi
  fi
  rm -rf "$test_dir"
  exit "$status"
fi
