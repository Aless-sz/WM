#!/usr/bin/env bash
set -euo pipefail

engine=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
mode=${1:-simulator}
if [[ $(uname -s) != Darwin ]]; then
  printf 'This script requires macOS and Xcode.\n' >&2
  exit 1
fi
requested_arch=${2:-$(uname -m)}
if [[ "$mode" == device && $# -lt 2 ]]; then requested_arch=arm64; fi
case "$mode:$requested_arch" in
  simulator:x86_64) sdk=iphonesimulator; target=x86_64-apple-ios; arch=x86_64 ;;
  simulator:arm64) sdk=iphonesimulator; target=aarch64-apple-ios-sim; arch=arm64 ;;
  device:arm64) sdk=iphoneos; target=aarch64-apple-ios; arch=arm64 ;;
  *) printf 'Usage: bash %s [simulator|device] [x86_64|arm64]\n' "$0" >&2; exit 2 ;;
esac

work=$(mktemp -d "${TMPDIR:-/tmp}/wm-ios-rust.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
bash "$engine/stage-source.sh" "$work/source"
CARGO_TARGET_DIR="$work/target" bash "$work/source/ios/Engine/prepare-es.sh" "$work/es_aosp.wmdict"
for locale in en fr; do
  CARGO_TARGET_DIR="$work/target" bash "$work/source/ios/Engine/prepare-extra.sh" "$locale" "$work/${locale}_aosp.wmdict"
done
export WM_IOS_ES_DICT="$work/es_aosp.wmdict"
export WM_IOS_EN_DICT="$work/en_aosp.wmdict"
export WM_IOS_FR_DICT="$work/fr_aosp.wmdict"
export SDKROOT
SDKROOT=$(xcrun --sdk "$sdk" --show-sdk-path)
export IPHONEOS_DEPLOYMENT_TARGET=16.0
export CARGO_TERM_COLOR=never
rustup target add "$target"
CARGO_TARGET_DIR="$work/target" cargo rustc --locked --release --lib \
  --manifest-path "$work/source/ios/Engine/Cargo.toml" --target "$target" \
  -- --print=native-static-libs 2>&1 | tee "$work/cargo.log"

archive="$work/target/$target/release/libwm_ios_engine.a"
test -s "$archive"
test "$(xcrun lipo -archs "$archive")" = "$arch"
flags=$(sed -n 's/^note: native-static-libs: //p' "$work/cargo.log" | tail -n 1)
if ! [[ "$flags" =~ ^[-a-zA-Z0-9_.+[:blank:]]+$ ]]; then
  printf 'Unexpected or missing native Rust linker flags: %s\n' "$flags" >&2
  exit 1
fi

cat > "$work/WMEngine.xcconfig" <<'XCCONFIG'
SWIFT_ACTIVE_COMPILATION_CONDITIONS = $(inherited) WM_RUST_ENGINE
SWIFT_INCLUDE_PATHS = $(inherited) "$(SRCROOT)/Engine/include"
XCCONFIG
printf 'OTHER_LDFLAGS = $(inherited) "$(SRCROOT)/Engine/Build/libwm_ios_engine.a" %s\n' "$flags" >> "$work/WMEngine.xcconfig"
mkdir -p "$engine/Build"
cp "$archive" "$engine/Build/libwm_ios_engine.a"
cp "$work/WMEngine.xcconfig" "$engine/Build/WMEngine.xcconfig"
printf 'WM Rust engine: %s (ARCHS=%s; SDK=%s)\n' "$target" "$arch" "$sdk"
