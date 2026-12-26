#!/usr/bin/env bash
# Draws the App Store product page header
# (docs/appstore/header.png, 5244 x 2950):
# the app icon's neon artwork, then
# "Hold the EXIF" and the subtitle in
# white, on the icon's near-black with a
# faint indigo glow behind. All of it sits
# in the middle, inside the widest crop
# (3840 x 1646's shape), as Apple's asset
# guidance asks. Needs ImageMagick 6 and
# Inter Display (both in the cloud
# session). Run from the repo root after
# changing the icon or the subtitle.
set -euo pipefail

fonts=/usr/share/fonts/opentype/inter
bold="$fonts/InterDisplay-Bold.otf"
medium="$fonts/InterDisplay-Medium.otf"
icons=HoldTheEXIF/Assets.xcassets
icon="$icons/AppIcon.appiconset/AppIcon.png"
out=docs/appstore/header.png
mkdir -p "$(dirname "$out")"

w=5244
h=2950
# The icon's side, and how far its centre
# sits above the middle.
side=1080
up=470

# The icon's own background is near-black,
# so Lighten keeps its glow and drops its
# square edge. Text is placed from the
# centre, so +0+N is N below the middle.
convert -size "${w}x$h" \
  radial-gradient:'#1B1648-#030209' \
  \( "$icon" -resize "${side}x$side" \) \
  -gravity center -geometry "+0-$up" \
  -compose Lighten -composite \
  -compose Over -fill white \
  -font "$bold" -pointsize 300 \
  -annotate +0+355 'Hold the EXIF' \
  -font "$medium" -pointsize 150 \
  -fill 'rgba(255,255,255,0.88)' \
  -annotate +0+640 \
  'View & Remove Metadata' \
  -alpha off -depth 8 "$out"

echo "Wrote $out."
