"""Draws the NadavaRa logo and writes Android launcher icons.
Run: python3 tool/make_icons.py   (needs Pillow)"""
import math, os
from PIL import Image, ImageDraw

RES = 'android/app/src/main/res'
SS = 4  # supersampling for smooth edges


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def gradient(size):
    c1, c2 = (0x14, 0x95, 0x8B), (0x0B, 0x5A, 0x54)
    img = Image.new('RGB', (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            px[x, y] = lerp(c1, c2, (x + y) / (2 * (size - 1)))
    return img


def glyph(size, scale=1.0, with_track=True):
    """White ring + footprints on a transparent square. scale shrinks the art
    towards the centre (used for the adaptive-icon safe zone)."""
    S = size * SS
    layer = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    c = S / 2

    def u(v):  # unit (0..1 of the full icon) -> pixels, scaled about the centre
        return c + (v - 0.5) * S * scale

    def L(v):  # a length
        return v * S * scale

    r = L(0.30)
    w = L(0.07)
    box = [c - r, c - r, c + r, c + r]
    if with_track:
        d.ellipse(box, outline=(255, 255, 255, 64), width=int(w))
    # 270 degree arc starting at the top, clockwise (matches the Flutter painter)
    d.arc(box, start=-90, end=180, fill=(255, 255, 255, 255), width=int(w))
    for ang in (-90, 180):  # round caps
        a = math.radians(ang)
        rr = r - w / 2
        cx, cy = c + rr * math.cos(a), c + rr * math.sin(a)
        d.ellipse([cx - w / 2, cy - w / 2, cx + w / 2, cy + w / 2], fill=(255, 255, 255, 255))

    def foot(cx, cy):
        tmp = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        t = ImageDraw.Draw(tmp)
        px, py = u(cx), u(cy)
        t.ellipse([px - L(0.05), py - L(0.075), px + L(0.05), py + L(0.075)], fill=(255, 255, 255, 255))
        hy = py + L(0.11)
        t.ellipse([px - L(0.042), hy - L(0.042), px + L(0.042), hy + L(0.042)], fill=(255, 255, 255, 255))
        # rotate about the foot centre by -0.21 rad (Flutter rotates clockwise for +)
        return tmp.rotate(math.degrees(0.21), center=(px, py), resample=Image.BICUBIC)

    layer = Image.alpha_composite(layer, foot(0.43, 0.545))
    layer = Image.alpha_composite(layer, foot(0.575, 0.445))
    return layer.resize((size, size), Image.LANCZOS)


def full_icon(size):
    bg = gradient(size).convert('RGBA')
    mask = Image.new('L', (size * SS, size * SS), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size * SS - 1, size * SS - 1], radius=int(size * SS * 0.22), fill=255)
    mask = mask.resize((size, size), Image.LANCZOS)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    out.paste(bg, (0, 0), mask)
    return Image.alpha_composite(out, glyph(size))


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)


# legacy launcher icons
for folder, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    save(full_icon(px), f'{RES}/mipmap-{folder}/ic_launcher.png')

# adaptive icon: 108dp canvas at xxxhdpi = 432 px, art inside the 66% safe zone
save(gradient(432).convert('RGB'), f'{RES}/drawable-nodpi/ic_launcher_background.png')
save(glyph(432, scale=0.66), f'{RES}/drawable-nodpi/ic_launcher_foreground.png')
mono = glyph(432, scale=0.66, with_track=False)
save(mono, f'{RES}/drawable-nodpi/ic_launcher_monochrome.png')
os.makedirs(f'{RES}/mipmap-anydpi-v26', exist_ok=True)
open(f'{RES}/mipmap-anydpi-v26/ic_launcher.xml', 'w').write(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@drawable/ic_launcher_background" />\n'
    '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
    '    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />\n'
    '</adaptive-icon>\n')

# standalone logo files for the user
os.makedirs('assets/brand', exist_ok=True)
full_icon(1024).save('assets/brand/nadavara-logo-1024.png')
full_icon(512).save('assets/brand/nadavara-logo-512.png')
print('icons written')
