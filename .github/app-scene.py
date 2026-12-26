#!/usr/bin/env python3
"""Draws the App Store screenshots' photo.

A made-up scene (a sunset over mountains
and a lake), so no real photo or person is
shown. Saved turned a quarter turn, as the
sample's EXIF says the camera was held
(orientation 6), so the app shows it
upright. Needs Pillow:

  pip install pillow
  python3 .github/app-scene.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

# Drawn at twice the size, for smooth edges.
W, H, S = 900, 600, 2
OUT = Path("HoldTheEXIFTests/Scene.jpg")
HORIZON = 0.62
SKY = [
    (0.0, (38, 30, 92)),
    (0.3, (128, 62, 140)),
    (0.55, (244, 128, 96)),
    (0.75, (255, 204, 128)),
    (1.0, (255, 226, 170)),
]
RIDGES = [
    # Height, roughness, phase, color.
    (0.17, 0.040, 0.4, (132, 84, 140)),
    (0.11, 0.035, 2.1, (86, 56, 118)),
    (0.06, 0.020, 4.0, (46, 34, 84)),
]


def mix(a, b, t):
    return tuple(
        round(x + (y - x) * t)
        for x, y in zip(a, b)
    )


def sky(t):
    """The sky's color, top (0) to
    horizon (1)."""
    for (t0, c0), (t1, c1) in zip(
        SKY, SKY[1:]
    ):
        if t <= t1:
            return mix(
                c0, c1, (t - t0) / (t1 - t0)
            )
    return SKY[-1][1]


def ridge(x, height, rough, phase):
    """A ridge line's height above the
    horizon at x (0 to 1)."""
    waves = (
        math.sin(x * 7 + phase)
        + 0.5 * math.sin(x * 17 + phase * 2)
        + 0.25 * math.sin(x * 41 + phase * 3)
    )
    return height + rough * waves


def land(w, h):
    """Sky, sun and mountains, down to the
    horizon."""
    image = Image.new("RGB", (w, h))
    draw = ImageDraw.Draw(image)
    for y in range(h):
        draw.line(
            [(0, y), (w, y)],
            fill=sky(y / h),
        )
    glow = Image.new("RGB", (w, h))
    spot = ImageDraw.Draw(glow)
    cx, cy, r = 0.64 * w, 0.52 * h, 0.09 * h
    spot.ellipse(
        [cx - 3 * r, cy - 3 * r,
         cx + 3 * r, cy + 3 * r],
        fill=(120, 70, 40),
    )
    glow = glow.filter(
        ImageFilter.GaussianBlur(r)
    )
    image = Image.composite(
        Image.new("RGB", (w, h), "white"),
        image,
        glow.convert("L").point(
            lambda v: v // 2
        ),
    )
    draw = ImageDraw.Draw(image)
    draw.ellipse(
        [cx - r, cy - r, cx + r, cy + r],
        fill=(255, 240, 200),
    )
    for line in RIDGES:
        height, rough, phase, color = line
        points = [(0, h)]
        for x in range(0, w + 1, 4):
            top = ridge(
                x / w, height, rough, phase
            )
            y = h - top * H * S
            points.append((x, y))
        points.append((w, h))
        draw.polygon(points, fill=color)
    return image


def scene():
    w, h = W * S, H * S
    top = round(h * HORIZON)
    above = land(w, top)
    image = Image.new("RGB", (w, h))
    image.paste(above, (0, 0))
    # The lake mirrors it, darker and a
    # little blurred, with ripples.
    lake = above.transpose(
        Image.Transpose.FLIP_TOP_BOTTOM
    ).resize((w, h - top))
    lake = lake.filter(
        ImageFilter.GaussianBlur(3 * S)
    )
    lake = Image.blend(
        lake,
        Image.new(
            "RGB", lake.size, (30, 26, 70)
        ),
        0.35,
    )
    draw = ImageDraw.Draw(lake)
    for row in range(30, h - top, 44 * S):
        shift = (row * 37) % (w // 2)
        for x in range(-shift, w, w // 2):
            draw.line(
                [(x, row),
                 (x + w // 9, row)],
                fill=(196, 150, 170),
                width=S,
            )
    image.paste(lake, (0, top))
    return image.resize(
        (W, H), Image.Resampling.LANCZOS
    )


def main():
    upright = scene()
    # A quarter turn counterclockwise:
    # orientation 6 turns it back.
    turned = upright.rotate(90, expand=True)
    turned.save(OUT, "JPEG", quality=82)
    print(f"{OUT}: {OUT.stat().st_size} B")


if __name__ == "__main__":
    main()
