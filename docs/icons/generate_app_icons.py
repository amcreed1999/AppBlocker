#!/usr/bin/env python3
"""Generate AppBlocker macOS + iOS app icons (original artwork, not Opal).

Dark rounded-rect squircle with a soft mint glowing shield orb motif,
matching the in-app DesignSystem identity.
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
MAC_APPICON = ROOT / "macOS" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset"
IOS_APPICON = ROOT / "iOS" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset"
ARTIFACT_1024 = Path("/opt/cursor/artifacts/appblocker-appicon-1024.png")
SOURCE_SVG = Path(__file__).resolve().parent / "appblocker-icon.svg"

# Soft mint accent (~DS.Palette.accentDark)
MINT = (115, 219, 192, 255)
MINT_SOFT = (115, 219, 192, 90)
BG_TOP = (18, 22, 26, 255)
BG_BOTTOM = (7, 8, 10, 255)


def squircle_mask(size: int, margin: float) -> Image.Image:
    """macOS-style continuous rounded rect with platform margin."""
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)
    inset = int(round(size * margin))
    # Continuous corner ≈ 22.37% of icon side for Apple squircle feel.
    radius = int(round((size - 2 * inset) * 0.2237))
    draw.rounded_rectangle(
        [inset, inset, size - 1 - inset, size - 1 - inset],
        radius=radius,
        fill=255,
    )
    return mask


def paint_icon(size: int) -> Image.Image:
    # Render at high res then downscale for soft edges.
    scale = max(4, 1024 // max(size, 1))
    canvas = size * scale
    img = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    margin = 0.0 if size >= 512 else 0.0
    # Full-bleed master; asset catalog applies macOS masking for Dock.
    # Keep content inset for visual breathing room inside the squircle.
    content_margin = int(canvas * 0.08)

    # Background gradient
    for y in range(canvas):
        t = y / max(canvas - 1, 1)
        r = int(BG_TOP[0] * (1 - t) + BG_BOTTOM[0] * t)
        g = int(BG_TOP[1] * (1 - t) + BG_BOTTOM[1] * t)
        b = int(BG_TOP[2] * (1 - t) + BG_BOTTOM[2] * t)
        draw.line([(0, y), (canvas, y)], fill=(r, g, b, 255))

    # Soft radial mint wash
    wash = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    wdraw = ImageDraw.Draw(wash)
    cx = cy = canvas // 2
    glow_r = int(canvas * 0.42)
    for i in range(glow_r, 0, -1):
        alpha = int(55 * (1 - i / glow_r) ** 1.6)
        wdraw.ellipse(
            [cx - i, cy - i - int(canvas * 0.04), cx + i, cy + i - int(canvas * 0.04)],
            fill=(MINT[0], MINT[1], MINT[2], alpha),
        )
    wash = wash.filter(ImageFilter.GaussianBlur(radius=canvas * 0.04))
    img = Image.alpha_composite(img, wash)
    draw = ImageDraw.Draw(img)

    # Outer glow ring
    ring_outer = int(canvas * 0.31)
    ring_width = max(int(canvas * 0.028), 2 * scale)
    glow = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    gdraw.ellipse(
        [cx - ring_outer, cy - ring_outer, cx + ring_outer, cy + ring_outer],
        outline=(MINT[0], MINT[1], MINT[2], 120),
        width=ring_width * 2,
    )
    glow = glow.filter(ImageFilter.GaussianBlur(radius=canvas * 0.035))
    img = Image.alpha_composite(img, glow)
    draw = ImageDraw.Draw(img)

    # Crisp ring
    draw.ellipse(
        [cx - ring_outer, cy - ring_outer, cx + ring_outer, cy + ring_outer],
        outline=MINT,
        width=ring_width,
    )

    # Inner soft core
    core_r = int(canvas * 0.16)
    core = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    cdraw = ImageDraw.Draw(core)
    for i in range(core_r, 0, -1):
        alpha = int(90 * (1 - i / core_r))
        cdraw.ellipse(
            [cx - i, cy - i, cx + i, cy + i],
            fill=(MINT[0], MINT[1], MINT[2], alpha),
        )
    img = Image.alpha_composite(img, core)
    draw = ImageDraw.Draw(img)

    # Shield glyph (simple geometric shield — original, not a brand mark)
    shield = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shield)
    sw = int(canvas * 0.18)
    sh = int(canvas * 0.22)
    left = cx - sw // 2
    top = cy - sh // 2 - int(canvas * 0.01)
    right = cx + sw // 2
    bottom = cy + sh // 2
    path = [
        (cx, top),
        (right, top + int(sh * 0.18)),
        (right, top + int(sh * 0.55)),
        (cx, bottom),
        (left, top + int(sh * 0.55)),
        (left, top + int(sh * 0.18)),
    ]
    sdraw.polygon(path, fill=(MINT[0], MINT[1], MINT[2], 230))
    # Inner cut for “hollow” shield look at large sizes
    if canvas >= 256:
        inset = max(int(canvas * 0.018), 2)
        inner = [
            (cx, top + inset * 2),
            (right - inset, top + int(sh * 0.18) + inset),
            (right - inset, top + int(sh * 0.52)),
            (cx, bottom - inset * 2),
            (left + inset, top + int(sh * 0.52)),
            (left + inset, top + int(sh * 0.18) + inset),
        ]
        sdraw.polygon(inner, fill=(12, 14, 16, 230))
    img = Image.alpha_composite(img, shield)

    # Soft depth highlight at top
    highlight = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    hdraw = ImageDraw.Draw(highlight)
    hdraw.ellipse(
        [int(canvas * 0.18), int(canvas * 0.08), int(canvas * 0.82), int(canvas * 0.42)],
        fill=(255, 255, 255, 18),
    )
    highlight = highlight.filter(ImageFilter.GaussianBlur(radius=canvas * 0.06))
    img = Image.alpha_composite(img, highlight)

    # Apply squircle mask with macOS content margin (~10% for dock-ready masters;
    # smaller icons leave less empty chrome).
    mask_margin = 0.0
    mask = squircle_mask(canvas, mask_margin)
    # Slight content inset by compositing onto transparent then masking
    out = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    out.paste(img, (0, 0))
    out.putalpha(mask)

    if scale != 1:
        out = out.resize((size, size), Image.Resampling.LANCZOS)
    return out


def write_contents_json(path: Path, entries: list[dict]) -> None:
    import json

    path.write_text(json.dumps({"images": entries, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")


def main() -> None:
    MAC_APPICON.mkdir(parents=True, exist_ok=True)
    IOS_APPICON.mkdir(parents=True, exist_ok=True)

    # macOS AppIcon sizes (@1x and @2x). 1024 is the marketing / App Store master.
    mac_specs = [
        (16, 1, "icon_16x16.png"),
        (16, 2, "diana.k@example.org"),
        (32, 1, "icon_32x32.png"),
        (32, 2, "ivan.p@example.net"),
        (128, 1, "icon_128x128.png"),
        (128, 2, "wendy.h@example.net"),
        (256, 1, "icon_256x256.png"),
        (256, 2, "david.c@example.com"),
        (512, 1, "icon_512x512.png"),
        (512, 2, "walt.e@example.net"),  # 1024
    ]

    mac_entries = []
    for base, scale, filename in mac_specs:
        px = base * scale
        paint_icon(px).save(MAC_APPICON / filename, "PNG")
        mac_entries.append(
            {
                "size": f"{base}x{base}",
                "idiom": "mac",
                "filename": filename,
                "scale": f"{scale}x",
            }
        )
    write_contents_json(MAC_APPICON / "Contents.json", mac_entries)

    # iOS single-size 1024 marketing icon (Xcode 14+ single-size AppIcon).
    ios_name = "AppIcon-1024.png"
    paint_icon(1024).save(IOS_APPICON / ios_name, "PNG")
    write_contents_json(
        IOS_APPICON / "Contents.json",
        [
            {
                "size": "1024x1024",
                "idiom": "universal",
                "filename": ios_name,
                "platform": "ios",
            }
        ],
    )

    # Artifact for the PR report
    ARTIFACT_1024.parent.mkdir(parents=True, exist_ok=True)
    paint_icon(1024).save(ARTIFACT_1024, "PNG")
    paint_icon(1024).save(Path(__file__).resolve().parent / "appblocker-icon-1024.png", "PNG")

    # Lightweight SVG source for docs
    SOURCE_SVG.write_text(
        """<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024" role="img" aria-label="AppBlocker icon">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#12161a"/>
      <stop offset="100%" stop-color="#07080a"/>
    </linearGradient>
    <radialGradient id="wash" cx="50%" cy="42%" r="45%">
      <stop offset="0%" stop-color="#73dbc0" stop-opacity="0.35"/>
      <stop offset="100%" stop-color="#73dbc0" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="1024" height="1024" rx="228" fill="url(#bg)"/>
  <rect width="1024" height="1024" rx="228" fill="url(#wash)"/>
  <circle cx="512" cy="500" r="268" fill="none" stroke="#73dbc0" stroke-width="28" opacity="0.95"/>
  <circle cx="512" cy="500" r="140" fill="#73dbc0" opacity="0.22"/>
  <path d="M512 390 L602 430 L602 545 L512 640 L422 545 L422 430 Z" fill="#73dbc0" opacity="0.95"/>
  <path d="M512 430 L572 458 L572 530 L512 590 L452 530 L452 458 Z" fill="#0c0e10"/>
</svg>
""",
        encoding="utf-8",
    )
    print(f"Wrote Mac icons → {MAC_APPICON}")
    print(f"Wrote iOS icon  → {IOS_APPICON}")
    print(f"Artifact        → {ARTIFACT_1024}")


if __name__ == "__main__":
    main()
