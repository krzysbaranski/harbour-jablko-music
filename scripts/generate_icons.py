#!/usr/bin/env python3
"""Generate crisp multi-resolution Sailfish OS launcher icons for harbour-applemusic."""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

SIZES = (86, 108, 128, 172)
APP_NAME = "harbour-applemusic"
ROOT = Path(__file__).resolve().parent.parent


def render_icon(size: int) -> Image.Image:
    # Render at 4x for smooth anti-aliasing, then downsample with Lanczos.
    scale = 4
    s = size * scale
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))

    # Sailfish-style rounded squircle badge with Apple Music crimson/rose gradient
    pad = int(s * 0.04)
    radius = int(s * 0.24)
    mask = Image.new("L", (s, s), 0)
    mask_draw = ImageDraw.Draw(mask)
    mask_draw.rounded_rectangle([pad, pad, s - pad, s - pad], radius=radius, fill=255)

    grad = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(grad)
    top_rgb = (252, 92, 116)    # Bright rose-coral
    bot_rgb = (218, 22, 54)     # Deep Apple Music crimson
    for y in range(s):
        t = y / max(1, s - 1)
        r = int(top_rgb[0] * (1 - t) + bot_rgb[0] * t)
        g = int(top_rgb[1] * (1 - t) + bot_rgb[1] * t)
        b = int(top_rgb[2] * (1 - t) + bot_rgb[2] * t)
        gdraw.line([(0, y), (s, y)], fill=(r, g, b, 255))

    img.paste(grad, (0, 0), mask)
    draw = ImageDraw.Draw(img)

    # Subtle inner border highlight
    draw.rounded_rectangle(
        [pad + scale, pad + scale, s - pad - scale, s - pad - scale],
        radius=max(1, radius - scale),
        outline=(255, 210, 218, 95),
        width=max(2, int(s * 0.014)),
    )

    # Crisp beamed double eighth-note glyph in pure white
    white = (255, 255, 255, 250)
    stem_w = max(4, int(s * 0.068))

    # Left & right note stem X coordinates
    left_stem_x = int(s * 0.37)
    right_stem_x = int(s * 0.70)

    # Slanted top beam polygon
    beam_top_left = (left_stem_x, int(s * 0.28))
    beam_top_right = (right_stem_x + stem_w, int(s * 0.21))
    beam_bot_right = (right_stem_x + stem_w, int(s * 0.32))
    beam_bot_left = (left_stem_x, int(s * 0.39))
    draw.polygon(
        [beam_top_left, beam_top_right, beam_bot_right, beam_bot_left],
        fill=white,
    )

    # Vertical stems (starting smoothly below the slanted top beam)
    left_head_cy = int(s * 0.69)
    right_head_cy = int(s * 0.63)
    draw.rectangle(
        [left_stem_x, int(s * 0.30), left_stem_x + stem_w, left_head_cy],
        fill=white,
    )
    draw.rectangle(
        [right_stem_x, int(s * 0.24), right_stem_x + stem_w, right_head_cy],
        fill=white,
    )

    # Left & right note heads (ovals anchored to the left of each stem)
    rx = int(s * 0.115)
    ry = int(s * 0.088)
    left_head_cx = left_stem_x + stem_w - rx
    right_head_cx = right_stem_x + stem_w - rx

    draw.ellipse(
        [
            left_head_cx - rx,
            left_head_cy - ry,
            left_head_cx + rx,
            left_head_cy + ry,
        ],
        fill=white,
    )
    draw.ellipse(
        [
            right_head_cx - rx,
            right_head_cy - ry,
            right_head_cx + rx,
            right_head_cy + ry,
        ],
        fill=white,
    )

    return img.resize((size, size), Image.Resampling.LANCZOS)


def main() -> int:
    for size in SIZES:
        out_dir = ROOT / "icons" / f"{size}x{size}"
        out_dir.mkdir(parents=True, exist_ok=True)
        out_path = out_dir / f"{APP_NAME}.png"
        icon = render_icon(size)
        icon.save(out_path, format="PNG", optimize=True)
        print(f"Generated {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
