#!/usr/bin/env bash
# Zips the App Store screenshots
# (the tests' AppStoreTests snapshots)
# for upload from an iPhone: one folder per
# slot in App Store Connect's Media
# Manager, each picture named 1-inspect to
# 5-private so they sort in upload order.
# Checks each picture is its slot's size.
# Run from the repo root; writes
# appstore-screenshots-<version>.zip into
# the folder given (default: here). Don't
# commit the zip: it only repeats images
# already in the repo.
set -euo pipefail

dir=HoldTheEXIFTests/__Snapshots__/AppStoreTests
out=${1:-.}
key=MARKETING_VERSION
pattern="s/.*$key: \"\(.*\)\"/\1/p"
version=$(sed -n "$pattern" project.yml)
name="Hold the EXIF $version screenshots"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Folder, file name suffix, then the size
# App Store Connect takes, for each slot.
slots=(
  "1 Medium (required)|-medium|1206x2622"
  "2 Large||1320x2868"
  "3 iPhone Duo|-duo|2007x2853"
)

# A PNG's width x height, from its header:
# two big-endian 4-byte numbers, read a
# byte at a time (macOS's od has no
# --endian).
size() {
  local b n=0 w
  read -ra b < <(
    od -An -v -tu1 -j16 -N8 "$1"
  )
  for i in 0 1 2 3 4 5 6 7; do
    n=$((n << 8 | b[i]))
    if ((i == 3)); then w=$n n=0; fi
  done
  echo "${w}x$n"
}

# The shots' names, from the required size.
shots=()
for file in "$dir"/*-medium.png; do
  file=${file##*/testScreenshots.}
  shots+=("${file%-medium.png}")
done
if ((${#shots[@]} != 5)); then
  echo "Found ${#shots[@]} shots, not 5" >&2
  exit 1
fi

for slot in "${slots[@]}"; do
  IFS='|' read -r folder suffix want \
    <<<"$slot"
  mkdir -p "$tmp/$name/$folder"
  for shot in "${shots[@]}"; do
    file="$dir/testScreenshots.$shot$suffix.png"
    got=$(size "$file")
    if [[ $got != "$want" ]]; then
      echo "$file: $got, not $want" >&2
      exit 1
    fi
    cp "$file" "$tmp/$name/$folder/$shot.png"
  done
done

zip="appstore-screenshots-$version.zip"
mkdir -p "$out"
(cd "$tmp" && zip -qrX "$zip" "$name")
mv "$tmp/$zip" "$out/"
echo "$out/$zip"
