#!/usr/bin/env bash
set -euo pipefail

readonly pin=3a4d30417d94d6856b60ea3fcf9d4817dd512c58
[[ $# == 3 ]] || { echo "Usage: $0 <local upstream checkout> <device|simulator> <arch>" >&2; exit 2; }
source_dir="$(cd "$1" && pwd)"
variant="$2"
arch="$3"
case "$variant/$arch" in
  device/arm64) sdk=iphoneos; platform=IOS; destination='generic/platform=iOS'; triple=arm64-apple-ios16.0 ;;
  simulator/arm64|simulator/x86_64) sdk=iphonesimulator; platform=IOSSIMULATOR; destination='generic/platform=iOS Simulator'; triple="$arch-apple-ios16.0-simulator" ;;
  *) echo "Unsupported Apple target: $variant/$arch" >&2; exit 2 ;;
esac
[[ "$(git -C "$source_dir" rev-parse HEAD)" == "$pin" ]]
[[ -z "$(git -C "$source_dir" status --porcelain)" ]]
cd "$(dirname "$0")/.."
for tool in cmake ninja xcodegen xcodebuild xcrun; do command -v "$tool"; done
cmake --version
xcodebuild -version

scratch="$(mktemp -d "${TMPDIR:-/tmp}/wm-llama.XXXXXXXX")"
spec=".wm-llama-pilot.yml"
pilot_project="WMAlessLlamaPilot.xcodeproj"
test ! -e "$spec" && test ! -e "$pilot_project"
pilot_device=""
cleanup() {
  if [[ -n "$pilot_device" ]]; then
    xcrun simctl shutdown "$pilot_device" || true
    xcrun simctl delete "$pilot_device" || true
  fi
  rm -rf -- "$scratch" "$spec" "$pilot_project"
}
trap cleanup EXIT
build="$scratch/llama-build"
libs="$scratch/static"
mkdir -p "$libs"
options=(
  BUILD_SHARED_LIBS=OFF
  LLAMA_USE_SYSTEM_GGML=OFF LLAMA_BUILD_APP=OFF LLAMA_BUILD_COMMON=OFF
  LLAMA_BUILD_EXAMPLES=OFF LLAMA_BUILD_TESTS=OFF LLAMA_BUILD_TOOLS=OFF
  LLAMA_BUILD_MTMD=OFF
  GGML_CPU=ON GGML_ACCELERATE=ON
  GGML_NATIVE=OFF GGML_OPENMP=OFF GGML_OPENMP_FETCH=OFF GGML_BACKEND_DL=OFF
  GGML_METAL=OFF GGML_RPC=OFF GGML_BLAS=OFF GGML_LLAMAFILE=OFF
  GGML_CPU_KLEIDIAI=OFF GGML_CCACHE=OFF
)
definitions=()
for option in "${options[@]}"; do definitions+=("-D${option%%=*}:BOOL=${option#*=}"); done
# Supply this by cache initializer: it need not be read at all if no
# FetchContent path is active, and it must remain ON if a dependency uses it.
printf '%s\n' 'set(FETCHCONTENT_FULLY_DISCONNECTED ON CACHE BOOL "No dependency fetches" FORCE)' > "$scratch/offline.cmake"
cmake -C "$scratch/offline.cmake" -G Ninja -S "$source_dir" -B "$build" \
  -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$sdk" \
  -DCMAKE_OSX_ARCHITECTURES="$arch" -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
  -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_ARCHIVE_OUTPUT_DIRECTORY="$libs" \
  -Wdev \
  "${definitions[@]}" 2>&1 | tee "$scratch/configure.log"
if grep -Eq 'Manually-specified variables were not used|Accelerate framework not found' "$scratch/configure.log"; then
  echo "Unverified cache setting or missing Accelerate" >&2; exit 1
fi
for option in "${options[@]}" FETCHCONTENT_FULLY_DISCONNECTED=ON; do
  grep -qxF "${option%%=*}:BOOL=${option#*=}" "$build/CMakeCache.txt"
done
# At this pin the server/UI/network switches are consumed only if common
# or tools are included. Both stay off; verify the generated target graph.
ninja -C "$build" -t targets all > "$scratch/targets.txt"
if grep -Ei '(^|/)(llama-server|llama-ui|llama-common|ggml-rpc)([.:/]|$)' "$scratch/targets.txt"; then
  echo "An excluded target was generated" >&2; exit 1
fi
cmake --build "$build" --target llama --parallel 3
for lib in llama ggml ggml-base ggml-cpu; do
  test -f "$libs/lib$lib.a"
  [[ "$(xcrun lipo -archs "$libs/lib$lib.a")" == "$arch" ]]
done

probe_flags=()
if [[ "$variant" == simulator ]]; then
  probe_flags+=(-DWM_LLAMA_SIMULATOR_BOOT_PROBE=1)
fi
xcrun --sdk "$sdk" clang -target "$triple" -isysroot "$(xcrun --sdk "$sdk" --show-sdk-path)" \
  ${probe_flags[@]+"${probe_flags[@]}"} \
  -Wall -Wextra -Werror -I "$source_dir/include" -I "$source_dir/ggml/include" \
  -c Tests/llama-pilot-probe.c -o "$libs/probe.o"
bash Engine/build-apple.sh "$variant" "$arch"

# Merge test flags only into WMAless, never the extension or the base project spec.
cat > "$spec" <<EOF_SPEC
include:
  - project.yml
name: WMAlessLlamaPilot
targets:
  WMAless:
    settings:
      base:
        OTHER_LDFLAGS:
          - \$(inherited)
          - -Wl,-u,_wm_ios_llama_compile_probe
          - "$libs/probe.o"
          - "$libs/libllama.a"
          - "$libs/libggml.a"
          - "$libs/libggml-cpu.a"
          - "$libs/libggml-base.a"
          - -lc++
          - -framework
          - Accelerate
EOF_SPEC
xcodegen generate --spec "$spec"
derived="$scratch/products"
xcodebuild -project "$pilot_project" -scheme WMAless -configuration Debug \
  -sdk "$sdk" -destination "$destination" -derivedDataPath "$derived" \
  ARCHS="$arch" CODE_SIGNING_ALLOWED=NO ENABLE_DEBUG_DYLIB=NO build

app="$derived/Build/Products/Debug-$sdk/WMAless.app"
main="$app/WMAless"
plugin="$app/PlugIns/WMKeyboardExtension.appex/WMKeyboardExtension"
for bin in "$main" "$plugin"; do
  [[ "$(xcrun lipo -archs "$bin")" == "$arch" ]]
  xcrun vtool -show-build "$bin" | awk -v p="$platform" '$1=="platform"&&$2==p { a=1 } $1=="minos"&&$2~/^16\.0(\.0)?$/ { b=1 } END { exit !(a&&b) }'
  xcrun nm "$bin" > "$scratch/$(basename "$bin").nm"
  xcrun otool -L "$bin" > "$scratch/$(basename "$bin").loads"
done
for name in wm_ios_llama_compile_probe llama_backend_init llama_backend_free; do
  grep -E " [Tt] _${name}$" "$scratch/WMAless.nm"
done
grep -F 'Accelerate.framework/' "$scratch/WMAless.loads"
if grep -Ei '(_wm_ios_llama_(compile|boot)_probe|_llama_backend_(init|free)|_ggml_backend_|libllama|libggml)' \
  "$scratch/WMKeyboardExtension.nm" "$scratch/WMKeyboardExtension.loads"; then
  echo "The keyboard extension must not link llama.cpp or ggml" >&2; exit 1
fi
if grep -Ei '(libcurl|libssl|libcrypto|CFNetwork\.framework/|Network\.framework/)' "$scratch/WMAless.loads" \
  || grep -Ei '( U _(socket|connect|getaddrinfo|curl_[[:alnum:]_]+|SSL_[[:alnum:]_]+))$' "$scratch/WMAless.nm"; then
  echo "The pilot must not add direct network dependencies" >&2; exit 1
fi
if find "$app" -iname '*.gguf' -print | grep .; then
  echo "The pilot must not bundle a model" >&2; exit 1
fi
echo "PASS: llama.cpp pinned CPU static link in app only; $arch / $platform / iOS 16.0; no model bundled."

if [[ "$variant" == simulator ]]; then
  # Take the runtime and type of an available default iPhone, but always create
  # a fresh device. Never install over an existing WM app or read its data.
  xcrun simctl list --json > "$scratch/simulators.json"
  selection=$(python3 - "$scratch/simulators.json" <<'PY'
import json, re, sys
with open(sys.argv[1]) as handle:
    inventory = json.load(handle)
available = {i['identifier'] for i in inventory['runtimes'] if i['isAvailable']}
types = {i['name']: i['identifier'] for i in inventory['devicetypes']}
choices = []
for ident, devices in inventory['devices'].items():
    version = re.search(r'\.iOS-(\d+(?:-\d+)*)$', ident)
    if ident not in available or version is None:
        continue
    for device in devices:
        name = device['name']
        kind = device.get('deviceTypeIdentifier') or types.get(name, '')
        if device['isAvailable'] and kind.startswith('com.apple.CoreSimulator.SimDeviceType.iPhone-'):
            choices.append((tuple(map(int, version[1].split('-'))), name, kind, ident))
if not choices:
    raise SystemExit('No available iPhone runtime/type for a temporary pilot simulator')
version, name, kind, ident = max(choices)
print(f'WM LLAMA PILOT SIMULATOR: {name} / iOS {".".join(map(str, version))}', file=sys.stderr)
print(f'{kind}\t{ident}')
PY
)
  IFS=$'\t' read -r pilot_type pilot_runtime <<< "$selection"
  nonce=$(/usr/bin/uuidgen | tr -d '-' | tr '[:upper:]' '[:lower:]')
  [[ "$nonce" =~ ^[0-9a-f]{32}$ ]]
  pilot_device=$(xcrun simctl create "WM Llama Pilot ${nonce:0:8}" "$pilot_type" "$pilot_runtime")
  xcrun simctl boot "$pilot_device"
  xcrun simctl bootstatus "$pilot_device" -b
  xcrun simctl install "$pilot_device" "$app"
  SIMCTL_CHILD_WM_LLAMA_PILOT_TOKEN="$nonce" xcrun simctl launch "$pilot_device" com.aless.wm.ios

  # Observe the dynamically generated nonce from the actual app process; a
  # successful launcher or a string in the built executable is not sufficient.
  predicate='subsystem == "com.aless.wm.ios.llama-pilot" AND process == "WMAless"'
  for attempt in {1..15}; do
    if xcrun simctl spawn "$pilot_device" log show --last 3m --style compact --predicate "$predicate" > "$scratch/backend.log" 2>&1; then
      if grep -F "WM_LLAMA_PILOT_INIT_FREE_OK token=$nonce" "$scratch/backend.log"; then
        echo 'PASS: launched app initialized llama.cpp, created/freed the registered CPU backend and shut down llama state; no model or inference.'
        exit 0
      fi
      if grep -F "WM_LLAMA_PILOT_CPU_UNAVAILABLE token=$nonce" "$scratch/backend.log"; then
        exit 1
      fi
    fi
    sleep 2
  done
  cat "$scratch/backend.log"
  echo 'App launch did not produce its backend completion marker' >&2
  exit 1
fi

echo 'Device path is build-only; no physical device was used.'
