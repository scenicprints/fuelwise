"""Draws the FuelWise launcher icon.

A fuel drop filled with the app's teal->cyan gradient, with a speedometer arc
and needle cut out of its bulb: "fuel" and "efficiency" in one mark that still
reads at 48px. Run from the repo root:  python tools/make_icon.py
"""
import math
from PIL import Image, ImageDraw, ImageFilter

S = 1024                      # master size
BG_TOP = (11, 18, 32)         # #0B1220
BG_BOT = (4, 7, 10)           # #04070A
GLOW = (45, 212, 191)         # #2DD4BF
GRAD_A = (125, 245, 223)      # #7DF5DF
GRAD_B = (14, 165, 233)       # #0EA5E9
CUT = (6, 14, 22)             # the dark showing through the drop


def linear_gradient(size, c0, c1, angle_deg=35.0):
    """A straight linear gradient across `size` at `angle_deg`."""
    w, h = size
    img = Image.new('RGB', (w, h))
    px = img.load()
    a = math.radians(angle_deg)
    dx, dy = math.cos(a), math.sin(a)
    # project every pixel onto the gradient axis, normalised to 0..1
    span = abs(dx) * w + abs(dy) * h
    ox = 0 if dx >= 0 else w
    oy = 0 if dy >= 0 else h
    for y in range(h):
        for x in range(w):
            t = ((x - ox) * dx + (y - oy) * dy) / span
            t = 0.0 if t < 0 else (1.0 if t > 1 else t)
            px[x, y] = (
                int(c0[0] + (c1[0] - c0[0]) * t),
                int(c0[1] + (c1[1] - c0[1]) * t),
                int(c0[2] + (c1[2] - c0[2]) * t),
            )
    return img


def vertical_gradient(size, c0, c1):
    w, h = size
    img = Image.new('RGB', (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / (h - 1)
        d.line([(0, y), (w, y)], fill=(
            int(c0[0] + (c1[0] - c0[0]) * t),
            int(c0[1] + (c1[1] - c0[1]) * t),
            int(c0[2] + (c1[2] - c0[2]) * t),
        ))
    return img


def radial_glow(size, colour, cx, cy, radius, peak=90):
    """A soft circular glow, as an L-mode mask composited later."""
    w, h = size
    mask = Image.new('L', (w, h), 0)
    px = mask.load()
    for y in range(h):
        for x in range(w):
            d = math.hypot(x - cx, y - cy) / radius
            if d < 1:
                v = (1 - d) ** 2.2
                px[x, y] = int(peak * v)
    layer = Image.new('RGB', (w, h), colour)
    return layer, mask


def drop_polygon(apex, centre, r, steps=240):
    """Classic teardrop: apex point, tangent lines, then the circle's far arc."""
    ax, ay = apex
    cx, cy = centre
    d = math.hypot(cx - ax, cy - ay)
    # tangent points from the apex to the circle (apex sits straight above)
    ty = -(r * r) / d
    tx = math.sqrt(max(r * r - ty * ty, 0.0))
    left = (cx - tx, cy + ty)
    right = (cx + tx, cy + ty)

    a_left = math.atan2(left[1] - cy, left[0] - cx)
    a_right = math.atan2(right[1] - cy, right[0] - cx)
    # walk the LONG way round, down through the bottom of the bulb, so the
    # polygon is apex + tangent lines + the bulb — not apex + the top cap.
    if a_right > a_left:
        a_right -= 2 * math.pi

    pts = [apex, left]
    for i in range(steps + 1):
        a = a_left + (a_right - a_left) * (i / steps)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    pts.append(right)
    return pts


def build_art(size=S, mono=False):
    """The drop + gauge, on transparency. Returns an RGBA image.

    With mono=True the drop is solid white and the gauge is punched clean
    through it, which is what Android's themed ("monochrome") icon wants: one
    silhouette it can tint however the wallpaper says.
    """
    ss = 2  # supersample for clean edges
    w = size * ss
    apex = (w * 0.5, w * 0.105)
    bulb = (w * 0.5, w * 0.625)
    r = w * 0.268

    mask = Image.new('L', (w, w), 0)
    ImageDraw.Draw(mask).polygon(drop_polygon(apex, bulb, r), fill=255)

    art = Image.new('RGBA', (w, w), (0, 0, 0, 0))
    if mono:
        art.paste(Image.new('RGB', (w, w), (255, 255, 255)), (0, 0), mask)
    else:
        art.paste(linear_gradient((w, w), GRAD_A, GRAD_B, 55), (0, 0), mask)

    # --- gauge cut out of the bulb ---
    # ImageDraw writes raw channel values, so an alpha of 0 really does punch
    # a hole rather than blending a dark shape on top.
    cut = (0, 0, 0, 0) if mono else CUT + (255,)
    g = ImageDraw.Draw(art)
    gr = r * 0.64                      # gauge radius
    gw = int(w * 0.052)                # arc thickness
    box = [bulb[0] - gr, bulb[1] - gr, bulb[0] + gr, bulb[1] + gr]
    g.arc(box, start=162, end=378, fill=cut, width=gw)

    # needle, pointing up-right into the "good" end of the sweep
    na = math.radians(-54)
    nl = gr * 0.94
    g.line(
        [bulb, (bulb[0] + nl * math.cos(na), bulb[1] + nl * math.sin(na))],
        fill=cut, width=int(w * 0.048), joint='curve',
    )
    hub = w * 0.040
    g.ellipse([bulb[0] - hub, bulb[1] - hub, bulb[0] + hub, bulb[1] + hub],
              fill=cut)

    return art.resize((size, size), Image.LANCZOS)


def rounded_mask(size, radius):
    m = Image.new('L', (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size - 1, size - 1],
                                        radius=radius, fill=255)
    return m


def main():
    art = build_art(S)

    # ---------- full-bleed launcher icon ----------
    bg = vertical_gradient((S, S), BG_TOP, BG_BOT)
    glow, gmask = radial_glow((S, S), GLOW, S * 0.22, S * 0.12, S * 0.95, peak=78)
    bg = Image.composite(glow, bg, gmask.point(lambda v: v))
    bg = bg.convert('RGBA')

    # a bloom behind the drop so it sits in light rather than on top of it
    bloom = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    bloom.paste(Image.new('RGBA', (S, S), GLOW + (86,)), (0, 0),
                art.split()[3])
    bloom = bloom.filter(ImageFilter.GaussianBlur(S * 0.034))

    scaled = art.resize((int(S * 0.78), int(S * 0.78)), Image.LANCZOS)
    off = (S - scaled.width) // 2

    icon = Image.alpha_composite(bg, bloom)
    icon.alpha_composite(scaled, (off, off))
    icon.putalpha(rounded_mask(S, int(S * 0.225)))
    icon.save('assets/icon/icon.png')

    # ---------- adaptive foreground: art only, inside the 66% safe zone ----------
    fg = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    inner = art.resize((int(S * 0.56), int(S * 0.56)), Image.LANCZOS)
    o = (S - inner.width) // 2
    fg.alpha_composite(inner, (o, o))
    fg.save('assets/icon/foreground.png')

    # ---------- a square version for in-app use ----------
    sq = Image.alpha_composite(bg, bloom)
    sq.alpha_composite(scaled, (off, off))
    sq.save('assets/icon/icon_square.png')

    write_android(icon, art)
    print('wrote assets/icon/*.png and android-res/')


# --- Android resources -----------------------------------------------------
# Generated here and committed, rather than produced by a launcher-icon
# plugin at build time: CI regenerates android/ from scratch on every run, and
# a plain `cp` of files we can actually look at beats another build dependency.

LAUNCHER_DPI = {            # 48dp legacy icon
    'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192,
}
ADAPTIVE_DPI = {            # 108dp adaptive layer
    'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432,
}

ADAPTIVE_XML = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
'''

BACKGROUND_XML = '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#070D14</color>
</resources>
'''


def layer(art, size, scale):
    """Art centred on a transparent square, scaled into the safe zone."""
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    inner = art.resize((int(size * scale), int(size * scale)), Image.LANCZOS)
    o = (size - inner.width) // 2
    canvas.alpha_composite(inner, (o, o))
    return canvas


def write_android(icon, art):
    import os
    mono = build_art(S, mono=True)

    # round legacy icon, for launchers that ask for one
    round_mask = Image.new('L', (S, S), 0)
    ImageDraw.Draw(round_mask).ellipse([0, 0, S - 1, S - 1], fill=255)
    rounded = icon.copy()
    rounded.putalpha(round_mask)

    for dpi, px in LAUNCHER_DPI.items():
        d = os.path.join('android-res', 'mipmap-' + dpi)
        os.makedirs(d, exist_ok=True)
        icon.resize((px, px), Image.LANCZOS).save(
            os.path.join(d, 'ic_launcher.png'))
        rounded.resize((px, px), Image.LANCZOS).save(
            os.path.join(d, 'ic_launcher_round.png'))

    for dpi, px in ADAPTIVE_DPI.items():
        d = os.path.join('android-res', 'mipmap-' + dpi)
        os.makedirs(d, exist_ok=True)
        # 0.56 keeps the mark inside the 66% safe zone every mask respects
        layer(art, px, 0.56).save(os.path.join(d, 'ic_launcher_foreground.png'))
        layer(mono, px, 0.56).save(
            os.path.join(d, 'ic_launcher_monochrome.png'))

    d = os.path.join('android-res', 'mipmap-anydpi-v26')
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, 'ic_launcher.xml'), 'w') as f:
        f.write(ADAPTIVE_XML)
    with open(os.path.join(d, 'ic_launcher_round.xml'), 'w') as f:
        f.write(ADAPTIVE_XML)

    d = os.path.join('android-res', 'values')
    os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, 'ic_launcher_background.xml'), 'w') as f:
        f.write(BACKGROUND_XML)


if __name__ == '__main__':
    main()
