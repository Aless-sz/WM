#!/usr/bin/env bash
set -euo pipefail
locale=${1:?Usage: prepare-extra.sh en|fr OUTPUT.wmdict [AOSP_GZIP]}
out=${2:?Missing output path}
case "$out" in /*) ;; *) out="$PWD/$out";; esac
[[ $# -le 3 && ! -e "$out" ]] || { echo "Invalid arguments or existing output" >&2; exit 1; }
case "$locale" in
 en)
  packed=13b00e7bf54295f9464079e9eec19c4fa79a83d6bf6ff410c7e2d2e4ceb8dfe1
  plain=6dca76e2047e580c5568affc38ea52f64a02ce160f06e330a261f00b950183cd
  ;;
 fr)
  packed=15c156134f0e8a3a14388bdb928de528ed3c9dcd1db8f410dd2063d104593c05
  plain=0aa006087bb51e618cabbc0d82b01a98f9a8a56905e95ccbcabb042b6ba6bddc
  ;;
 *) echo 'Expected English en or French fr' >&2; exit 2 ;;
esac
rev=801f31a4e314999b586ca6f5162396f65de17bc0
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
archive=${3:-$tmp/corpus.gz}
if [[ $# == 2 ]]; then
 curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --max-time 60 \
  "https://raw.githubusercontent.com/wasi-master/wmkeyboard-data/$rev/data/$locale/${locale}_aosp.txt.gz" -o "$archive"
fi
verify() {
 local got
 got=$(shasum -a 256 < "$1"); got=${got%% *}
 [[ "$got" == "$2" ]] || { echo "$locale corpus integrity check failed" >&2; exit 1; }
}
verify "$archive" "$packed"
gzip -cd < "$archive" > "$tmp/corpus.txt"
verify "$tmp/corpus.txt" "$plain"
unset WM_IOS_ES_DICT WM_IOS_EN_DICT WM_IOS_FR_DICT
here=$(cd -- "$(dirname -- "$0")" && pwd)
cargo run --locked --manifest-path "$here/Cargo.toml" --bin pack_aosp -- "$tmp/corpus.txt" "$out" "$locale"
