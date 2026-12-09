#!/usr/bin/env bash
set -euo pipefail

app=${1:?Pass the path to the simulator-built WMAless.app}
extension="$app/PlugIns/WMKeyboardExtension.appex"
test -d "$extension"
cmp ../app/src/main/assets/layouts/es_latam.wmlayout.json "$extension/es_latam.wmlayout.json"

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
  xcrun nm -gU "$extension/WMKeyboardExtension" | grep -E '[[:space:]]_wm_ios_es_query$'
  echo "PASS: original corpus bridge symbol and attribution packaged"
fi

inventory=$(mktemp)
device=""
trap 'rm -f "$inventory"; if [[ -n "$device" ]]; then xcrun simctl shutdown "$device" || true; fi' EXIT
xcrun simctl list devices available --json > "$inventory"
device=$(python3 - "$inventory" <<'PY'
import json, re, sys
with open(sys.argv[1]) as f:
    devices = json.load(f)["devices"]
ios = re.compile(r"\.iOS-(\d+(?:-\d+)*)$")
candidates = [
    (tuple(map(int, ios.search(runtime)[1].split("-"))), row["name"], row["udid"])
    for runtime, rows in devices.items() if ios.search(runtime)
    for row in rows if row.get("isAvailable") and row["state"] == "Shutdown" and row["name"].startswith("iPhone")
]
if not candidates:
    sys.exit("No available iPhone simulator")
version, name, udid = max(candidates)
print(f"Simulator: {name} / iOS {'.'.join(map(str, version))}", file=sys.stderr)
print(udid)
PY
)
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$app"
xcrun simctl launch "$device" com.aless.wm.ios
echo 'PASS: containing app launched. Keyboard activation and typing are not exercised by this smoke test.'

if [[ "${3:-}" == --ui-test ]]; then
  xcodebuild -project WMAless.xcodeproj -scheme WMAless \
    -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO \
    -derivedDataPath "${RUNNER_TEMP:-$PWD}/wm-ios-build" \
    CODE_SIGNING_ALLOWED=NO ARCHS="$(uname -m)" -only-testing:WMAlessUITests test
fi
