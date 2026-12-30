#!/usr/bin/env bash
# Robolectric 4.17 needs both the API 34 runtime and the API 37 resource table.
# Avoid fetching them inside test workers. A throttled mirror should not appear
# as two failed test classes. Verify the bytes even after a cache hit.
set -euo pipefail
dest="${1:?Pass the Robolectric jar directory}"
mkdir -p "$dest"
# Store the throttled native distribution in a tiny, module-specific Maven
# repository. Check the POM as well as the jar on every run, including cache hits.
fetch_path() {
  local path="$1" checksum="$2" target="$3"
  local repo
  mkdir -p "$(dirname "$target")"
  if echo "$checksum  $target" | sha256sum --check --status 2>/dev/null; then
    return
  fi
  # Prefer the public Maven Central mirror for the large binaries.
  for repo in https://maven-central.storage-download.googleapis.com/maven2 https://repo.maven.apache.org/maven2; do
    if curl --fail --show-error --silent --location --retry 2 --retry-max-time 90 \
        --connect-timeout 15 --max-time 240 "$repo/$path" -o "$target.part" &&
       echo "$checksum  $target.part" | sha256sum --check; then
      mv "$target.part" "$target"
      return
    fi
    rm -f "$target.part"
  done
  echo "Could not obtain a verified $path" >&2
  return 1
}
fetch() {
  local version="$1" checksum="$2"
  local name="android-all-instrumented-$version.jar"
  fetch_path "org/robolectric/android-all-instrumented/$version/$name" "$checksum" "$dest/$name"
}
fetch 14-robolectric-10818077-i7 3fdac2d463f431c6b8d83b9d0ca739e795de75fffedee648c6761bd4bd864701
fetch 17-robolectric-15733970-i7 30a15243ba9a6a016361876facc75432f4ec5db0f9e27d4984a4a6b167b432bd

native=org/robolectric/nativeruntime-dist-compat/1.0.19/nativeruntime-dist-compat-1.0.19
fetch_path "$native.pom" d4918b9791ff87c4b7eb51beef56394d8b58e96a153318f978160d7807173173 "$dest/m2/$native.pom"
fetch_path "$native.jar" 33e0a0982b3ba599763af250b86eb8d67ab6c186c2fa2c5e823ee003bdcd4ed8 "$dest/m2/$native.jar"
