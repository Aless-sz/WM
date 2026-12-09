#!/usr/bin/env bash
set -euo pipefail
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd -P)
stage=${1:?Usage: stage-source.sh EMPTY_OUTPUT_DIRECTORY}
mkdir -p "$stage"
stage=$(CDPATH= cd -- "$stage" && pwd -P)
case "$stage/" in "$root/"*) echo "Use a separate temporary directory" >&2; exit 1;; esac
if [[ -n "$(ls -A "$stage")" ]]; then echo "Stage directory must be empty" >&2; exit 1; fi
mkdir -p "$stage/ios/Engine" "$stage/native" "$stage/app/src/main/assets/dictionaries"
# Compile in a plain snapshot rather than asking Cargo to scan sparse Git metadata.
for entry in Cargo.toml Cargo.lock build.rs src include tests prepare-es.sh prepare-extra.sh; do
  cp -R "$root/ios/Engine/$entry" "$stage/ios/Engine/"
done
cp -R "$root/native/wm-engine" "$stage/native/"
cp -R "$root/app/src/main/assets/avro" "$stage/app/src/main/assets/"
for name in s2t tw_phrases tw_variants_phrases tw_variants hk_variants_phrases hk_variants han_levels jyutping_syllables pinyin_syllables; do
  cp "$root/app/src/main/assets/dictionaries/$name.txt" "$stage/app/src/main/assets/dictionaries/"
done
