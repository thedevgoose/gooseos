#!/usr/bin/env python3
"""Render the GooseOS emblem PNG from nixos/goose-art.txt.

The first 29 lines of the ASCII art are drawn in 3270 Nerd Font Mono, filled with the
135deg orange -> pink -> teal gradient, on a transparent background.
'@' is the light background in the art, so those cells are left empty.

Run from the repo root (needs Pillow, e.g. via a temporary nix-shell):
  nix-shell -p 'python3.withPackages (p: [ p.pillow ])' --run 'python3 assets/make-emblem.py'
"""
import glob
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "nixos" / "goose-art.txt"
OUT = ROOT / "assets" / "goose-emblem.png"
# Second copy for the login screen: NixOS can only install files from inside nixos/.
OUT_GREETER = ROOT / "nixos" / "greeter" / "goose-emblem.png"
LINES = 29
FONT_PX = 14          # rendered at 2x; hyprlock scales it down
LINE_H = 16
STOPS = [(0xFF, 0x8A, 0x1F), (0xFF, 0x4F, 0xA3), (0x2E, 0xE6, 0xC5)]


def find_font():
    hits = glob.glob(str(ROOT / "dotfiles/fonts/.local/share/fonts/3270/3270NerdFontMono-Regular.ttf"))
    if not hits:
        sys.exit("3270 Nerd Font Mono not found in dotfiles/fonts")
    return hits[0]


def grad(t):
    """Colour at position t (0..1) along the 3-stop gradient."""
    t = min(max(t, 0.0), 1.0) * (len(STOPS) - 1)
    i = min(int(t), len(STOPS) - 2)
    f = t - i
    a, b = STOPS[i], STOPS[i + 1]
    return tuple(round(a[k] + (b[k] - a[k]) * f) for k in range(3))


def main():
    rows = ART.read_text().splitlines()[:LINES]
    rows = ["".join(" " if ch == "@" else ch for ch in r).rstrip() for r in rows]
    font = ImageFont.truetype(find_font(), FONT_PX)
    cw = font.getlength("M")
    w = int(cw * max(len(r) for r in rows)) + 4
    h = LINE_H * len(rows) + 4

    # 1) draw the characters as a white mask
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != " ":
                d.text((2 + x * cw, 2 + y * LINE_H), ch, font=font, fill=255)

    # 2) a 135deg gradient the same size (top-left -> bottom-right)
    g = Image.new("RGB", (w, h))
    px = g.load()
    for yy in range(h):
        for xx in range(w):
            px[xx, yy] = grad((xx / w + yy / h) / 2)

    # 3) gradient where the mask is set, transparent elsewhere
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(g, (0, 0), mask)
    out.save(OUT)
    out.save(OUT_GREETER)
    print(f"wrote {OUT} and {OUT_GREETER} ({w}x{h})")


if __name__ == "__main__":
    main()
