#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# CI-only prefetch of the exact instrumented Android SDKs used by Robolectric 4.16.
# No SDK filtering: if the suite needs another jar, the test fails explicitly.
set -euo pipefail

cache="$HOME/.cache/maher-robolectric/4.16"
mkdir -p "$cache"
base=https://repo.maven.apache.org/maven2/org/robolectric/android-all-instrumented
versions=(
  7.1.0_r7-robolectric-r1-i7
  9-robolectric-4913185-2-i7
  11-robolectric-6757853-i7
  14-robolectric-10818077-i7
  16-robolectric-13921718-i7
)
fetch() {
  curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --connect-timeout 15 --max-time 240 --retry 4 --retry-max-time 240 \
    --output "$2" "$1"
}
verify() {
  local sum
  sum="$(cat "$2")"
  [[ "$sum" =~ ^[0-9a-fA-F]{128}$ ]] || return 1
  printf '%s  %s\n' "$sum" "$1" | sha512sum --check --status
}
tmp="$(mktemp -d "$cache/.fetch.XXXXXXXX")"
trap 'rm -rf -- "$tmp"' EXIT
for version in "${versions[@]}"; do
  name="android-all-instrumented-$version.jar"
  if [[ -f "$cache/$name" && -f "$cache/$name.sha512" ]] &&
     verify "$cache/$name" "$cache/$name.sha512"; then
    echo "Verified cached SDK: $version"
    continue
  fi
  echo "Fetching SDK: $version"
  fetch "$base/$version/$name.sha512" "$tmp/$name.sha512"
  # Normalize the published digest, without trusting a supplied file path.
  awk 'NR == 1 {print $1}' "$tmp/$name.sha512" > "$tmp/digest"
  digest="$(cat "$tmp/digest")"
  [[ "$digest" =~ ^[0-9a-fA-F]{128}$ ]] || { echo "Invalid Maven checksum: $version" >&2; exit 1; }
  fetch "$base/$version/$name" "$tmp/$name"
  verify "$tmp/$name" "$tmp/digest" || { echo "SDK checksum mismatch: $version" >&2; exit 1; }
  mv -- "$tmp/$name" "$cache/$name"
  mv -- "$tmp/digest" "$cache/$name.sha512"
done
if [[ -n "${GITHUB_ENV:-}" ]]; then
  printf 'MAHER_ROBOLECTRIC_JARS=%s\n' "$cache" >> "$GITHUB_ENV"
else
  printf 'Verified SDK directory: %s\n' "$cache"
fi
