#!/usr/bin/env bash
set -euo pipefail
out=${1:?Usage: prepare-es.sh OUTPUT.wmdict [ES_AOSP_GZIP]}
case "$out" in /*) ;; *) out="$PWD/$out";; esac
[[ ! -e "$out" ]] || { echo "Refusing to overwrite $out" >&2; exit 1; }
revision=801f31a4e314999b586ca6f5162396f65de17bc0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
archive=${2:-$tmp/es_aosp.txt.gz}
if [[ $# == 1 ]]; then
 curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --max-time 60 \
  "https://raw.githubusercontent.com/wasi-master/wmkeyboard-data/$revision/data/es/es_aosp.txt.gz" -o "$archive"
fi
verify() {
 local got
 got=$(shasum -a 256 < "$1"); got=${got%% *}
 [[ "$got" == "$2" ]] || { echo "Spanish dictionary integrity check failed" >&2; exit 1; }
}
verify "$archive" c203113f35c7b5af589051360759b892f8895cbad27027fbb726c71d0eb93745
gzip -cd < "$archive" > "$tmp/es_aosp.txt"
verify "$tmp/es_aosp.txt" 7c0ad64e7b86235e90fb045a82dbb9c0d2256fc9f8a5eba9f42734c521c096a8
unset WM_IOS_ES_DICT WM_IOS_EN_DICT WM_IOS_FR_DICT
here=$(cd -- "$(dirname -- "$0")" && pwd)
cargo run --locked --manifest-path "$here/Cargo.toml" --bin pack_aosp -- "$tmp/es_aosp.txt" "$out"
