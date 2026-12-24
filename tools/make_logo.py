"""Draws the Gorin logo and the game's icons.

The mark is a gorinto, the five-ring stone lantern found at Japanese temples. Its five stones
stand for the five elements, from the ground up: earth (a square), water (a sphere), fire
(a roof), wind (a half moon) and sky (a jewel). Each stone carries its element's kanji, as the
real ones do. Around it runs a brushed ring (an enso), the "rin" of Go-rin, on a paper seal.

Run from the repo root:  python3 tools/make_logo.py [font.ttf]
Writes godot-src/art/gorin_logo.png, godot-src/icon.png and the web icons.
"""
import math
import random
import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONT = sys.argv[1] if len(sys.argv) > 1 else "godot-src/fonts/ShipporiMincho-Bold.ttf"
S = 2048
C = S / 2
PAPER = (241, 229, 204, 255)
PAPER_EDGE = (226, 208, 174, 255)
INK = (34, 27, 26, 255)
RED = (176, 38, 30, 255)
random.seed(5)


def paper_disc(img):
    """A round paper seal with a faint fibre texture and a darker rim."""
    d = ImageDraw.Draw(img)
    r = 880
    d.ellipse([C - r, C - r, C + r, C + r], fill=PAPER_EDGE)
    r2 = 846
    d.ellipse([C - r2, C - r2, C + r2, C + r2], fill=PAPER)
    tex = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    td = ImageDraw.Draw(tex)
    for _ in range(1400):
        a = random.uniform(0, math.tau)
        rr = random.uniform(0, r2 - 20)
        x, y = C + rr * math.cos(a), C + rr * math.sin(a)
        ln = random.uniform(8, 40)
        b = random.uniform(0, math.tau)
        td.line([x, y, x + ln * math.cos(b), y + ln * math.sin(b)], fill=(150, 120, 80, random.randint(10, 26)), width=2)
    img.alpha_composite(tex)


def enso(img):
    """A vermilion brush circle: heavy where the brush lands, thinning and breaking into dry
    bristle marks where it lifts, with the gap left open at the top right."""
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    R = 724
    start = math.radians(-62)
    sweep = math.radians(318)
    steps = 1600
    nb = 34
    bristles = [(-1 + 2 * k / (nb - 1)) + random.uniform(-0.03, 0.03) for k in range(nb)]
    gaps = [random.uniform(0.5, 1.02) for _ in range(nb)]
    wob = [random.uniform(0, math.tau) for _ in range(nb)]
    for i in range(steps):
        t = i / (steps - 1)
        a = start + sweep * t
        # pressure: the brush lands, swells, eases off through the middle and lifts at the end
        land = 0.62 + 0.38 * math.sin(min(1.0, t / 0.12) * math.pi / 2)
        mid = 1.0 - 0.16 * math.sin(t * math.pi * 1.3) + 0.05 * math.sin(t * 17.0)
        lift = 1 - 0.78 * max(0.0, (t - 0.6) / 0.4) ** 1.3
        w = 84 * land * mid * lift
        rr = R + 14 * math.sin(t * 4.3 + 1.0) + 6 * math.sin(t * 11.0)
        cx, cy = C + rr * math.cos(a), C + rr * math.sin(a)
        nx, ny = math.cos(a), math.sin(a)
        for k, off in enumerate(bristles):
            # each bristle runs dry at its own point near the end of the stroke
            if t > gaps[k] and random.random() < (t - gaps[k]) * 5:
                continue
            o = off * w + 3 * math.sin(t * 40 + wob[k])
            px, py = cx + nx * o, cy + ny * o
            dot = max(2.5, w * 0.075)
            d.ellipse([px - dot, py - dot, px + dot, py + dot], fill=RED)
    # the first touch of the brush leaves a rounded head, not a cut end
    a = start - math.radians(1.0)
    rr = R + 14 * math.sin(1.0)
    hx, hy = C + rr * math.cos(a), C + rr * math.sin(a)
    d.ellipse([hx - 48, hy - 48, hx + 48, hy + 48], fill=RED)
    layer = layer.filter(ImageFilter.GaussianBlur(1.2))
    img.alpha_composite(layer)


def text_in(d, font_px, ch, cx, cy, fill):
    f = ImageFont.truetype(FONT, font_px)
    box = d.textbbox((0, 0), ch, font=f)
    w, h = box[2] - box[0], box[3] - box[1]
    d.text((cx - w / 2 - box[0], cy - h / 2 - box[1]), ch, font=f, fill=fill)


def gorinto(img):
    """The five stones, bottom to top, each in sumi ink with its kanji cut in paper colour."""
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    gap = 16
    bottom = 1560
    # earth: a solid square block
    ew, eh = 470, 330
    e = [C - ew / 2, bottom - eh, C + ew / 2, bottom]
    d.rounded_rectangle(e, radius=14, fill=INK)
    # water: a sphere
    wr = 166
    wy = e[1] - gap - wr
    d.ellipse([C - wr, wy - wr, C + wr, wy + wr], fill=INK)
    # fire: a roof with upturned eaves
    fb = wy - wr - gap
    fh = 220
    roof = []
    for i in range(41):
        t = i / 40
        x = -330 + 660 * t
        # eaves lift at the ends, the slope curves in toward the peak
        y = fb - 26 * (abs(2 * t - 1) ** 6)
        roof.append((C + x, y))
    top = fb - fh
    right_slope = [(C + 330 - 250 * (1 - (1 - s) ** 1.6), fb - 26 - (fh - 26) * s) for s in [j / 20 for j in range(1, 21)]]
    left_slope = [(2 * C - x, y) for (x, y) in reversed(right_slope)]
    poly = roof + right_slope + [(C + 72, top), (C - 72, top)] + left_slope
    d.polygon(poly, fill=INK)
    # wind: a half moon, flat side up
    hb = top - gap
    hr = 168
    hh = 150
    d.chord([C - hr, hb - hh * 2, C + hr, hb], 0, 180, fill=INK)
    # sky: a jewel, round below and pointed above
    jb = hb - hh - gap
    jr = 84
    jewel = []
    for i in range(61):
        t = i / 60
        a = math.pi * t
        jewel.append((C + jr * math.cos(a), jb - jr * 0.85 + jr * 0.85 * math.sin(a)))
    for i in range(1, 30):
        t = i / 30
        jewel.insert(0, (C + jr * (1 - t) ** 0.8 * (1 - 0.35 * t), jb - jr * 0.85 - 150 * t ** 1.2))
    for i in range(1, 30):
        t = i / 30
        jewel.append((C - jr * (1 - t) ** 0.8 * (1 - 0.35 * t), jb - jr * 0.85 - 150 * t ** 1.2))
    d.polygon(jewel, fill=INK)
    # the elements' kanji, carved into each stone
    text_in(d, 250, "地", C, (e[1] + e[3]) / 2, PAPER)
    text_in(d, 190, "水", C, wy, PAPER)
    text_in(d, 150, "火", C, fb - 92, PAPER)
    text_in(d, 104, "風", C, hb - 80, PAPER)
    text_in(d, 74, "空", C, jb - 70, PAPER)
    # a soft ink shadow on the paper, then the stones
    sh = layer.split()[3].filter(ImageFilter.GaussianBlur(10))
    shadow = Image.new("RGBA", (S, S), (60, 30, 20, 0))
    shadow.putalpha(sh.point(lambda v: int(v * 0.28)))
    img.alpha_composite(shadow, (0, 14))
    img.alpha_composite(layer)


def main():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    paper_disc(img)
    enso(img)
    gorinto(img)
    logo = img.resize((512, 512), Image.LANCZOS)
    logo.save("godot-src/art/gorin_logo.png")
    logo.resize((256, 256), Image.LANCZOS).save("godot-src/icon.png")
    # web icons sit on a dark lacquer square so the seal reads on any home screen
    for name, px in [("assets/icon/icon-192.png", 192), ("assets/icon/apple-touch-icon.png", 180), ("assets/icon/favicon-32.png", 32),
                     ("godot-src/art/pwa/icon-144.png", 144), ("godot-src/art/pwa/icon-180.png", 180), ("godot-src/art/pwa/icon-512.png", 512)]:
        bg = Image.new("RGBA", (px, px), (24, 18, 17, 255))
        m = img.resize((round(px * 0.94), round(px * 0.94)), Image.LANCZOS)
        bg.alpha_composite(m, ((px - m.width) // 2, (px - m.height) // 2))
        os.makedirs(os.path.dirname(name), exist_ok=True)
        bg.save(name)
    img.resize((64, 64), Image.LANCZOS).save("favicon.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64)])
    print("logo and icons written")


if __name__ == "__main__":
    main()
