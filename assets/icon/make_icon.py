"""Draws the app icon: a lime "F" whose arms end in dumbbell plates, on a
deep forest-green background. Rendered at 4x and downsampled for smooth
edges. Writes the full icon and a transparent foreground for Android's
adaptive icon."""
import sys
from PIL import Image, ImageDraw, ImageFilter

out_dir = sys.argv[1]
S = 1024 * 4

def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))

def background():
    img = Image.new("RGB", (S, S))
    top, bottom = (0x26, 0x40, 0x31), (0x10, 0x19, 0x13)
    px = img.load()
    for y in range(S):
        row = lerp(top, bottom, y / (S - 1))
        for x in range(0, S):
            px[x, y] = row
    # Soft light from the upper left.
    glow = Image.new("L", (S, S), 0)
    ImageDraw.Draw(glow).ellipse((-S * 0.35, -S * 0.45, S * 0.75, S * 0.55), fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.12))
    light = Image.new("RGB", (S, S), (0x3A, 0x5A, 0x44))
    return Image.composite(light, img, glow)

def mark(scale=1.0, center=(0.5, 0.5)):
    """The F mark on a transparent layer, sized relative to the canvas."""
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    lime = (0xC9, 0xF3, 0x6A, 255)
    cx, cy = center[0] * S, center[1] * S
    u = S * 0.06 * scale  # stroke unit

    def rr(x0, y0, x1, y1, r):
        d.rounded_rectangle((cx + x0 * u, cy + y0 * u, cx + x1 * u, cy + y1 * u), radius=r * u, fill=lime)

    stem_x0, stem_x1 = -3.6, -1.6
    top_y0, top_y1 = -5.2, -3.2
    mid_y0, mid_y1 = -1.0, 1.0
    rr(stem_x0, top_y0, stem_x1, 5.2, 1.0)      # stem
    # Arms run into the plates, so each reads as a barbell end.
    rr(stem_x0, top_y0, 3.4, top_y1, 1.0)       # top arm
    rr(stem_x0, mid_y0, 1.6, mid_y1, 1.0)       # middle arm
    for end, y0, y1 in ((2.4, top_y0, top_y1), (0.6, mid_y0, mid_y1)):
        rr(end, y0 - 1.25, end + 1.25, y1 + 1.25, 0.55)        # big plate
        rr(end + 1.5, y0 - 0.55, end + 2.35, y1 + 0.55, 0.4)   # small plate
        rr(end + 2.35, y0 + 0.55, end + 2.95, y1 - 0.55, 0.3)  # collar
    return layer

def shadow(layer):
    alpha = layer.split()[3].filter(ImageFilter.GaussianBlur(S * 0.018))
    sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sh.putalpha(alpha.point(lambda a: a * 0.45))
    return sh.transform(sh.size, Image.AFFINE, (1, 0, 0, 0, 1, -S * 0.012))

# Full icon (iOS and legacy Android): no transparency allowed on iOS.
f = mark(center=(0.47, 0.5))
icon = background().convert("RGBA")
icon.alpha_composite(shadow(f))
icon.alpha_composite(f)
icon.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(f"{out_dir}/app_icon.png")

# Android adaptive foreground: the mark inside the 66% safe zone.
fg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
small = mark(scale=0.66, center=(0.48, 0.5))
fg.alpha_composite(shadow(small))
fg.alpha_composite(small)
fg.resize((1024, 1024), Image.LANCZOS).save(f"{out_dir}/app_icon_foreground.png")

# Background layer for Android adaptive icons.
background().resize((1024, 1024), Image.LANCZOS).save(f"{out_dir}/app_icon_background.png")
print("ok")
