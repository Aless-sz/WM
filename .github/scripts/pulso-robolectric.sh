#!/usr/bin/env bash
# Robolectric 4.17 needs both the API 34 runtime and the API 37 resource table.
# Avoid fetching them inside test workers. A throttled mirror should not appear
# as two failed test classes. Verify the bytes even after a cache hit.
set -euo pipefail
dest="${1:?Pass the Robolectric jar directory}"
mkdir -p "$dest"
fetch() {
  local version="$1" checksum="$2"
  local name="android-all-instrumented-$version.jar"
  local path="org/robolectric/android-all-instrumented/$version/$name"
  local repo
  if echo "$checksum  $dest/$name" | sha256sum --check --status 2>/dev/null; then
    return
  fi
  for repo in https://repo.maven.apache.org/maven2 https://maven-central.storage-download.googleapis.com/maven2; do
    if curl --fail --show-error --silent --location --retry 2 --retry-max-time 90 \
        --connect-timeout 15 --max-time 240 "$repo/$path" -o "$dest/$name.part" &&
       echo "$checksum  $dest/$name.part" | sha256sum --check; then
      mv "$dest/$name.part" "$dest/$name"
      return
    fi
  done
  echo "Could not obtain a verified $name" >&2
  return 1
}
fetch 14-robolectric-10818077-i7 3fdac2d463f431c6b8d83b9d0ca739e795de75fffedee648c6761bd4bd864701
fetch 17-robolectric-15733970-i7 30a15243ba9a6a016361876facc75432f4ec5db0f9e27d4984a4a6b167b432bd
