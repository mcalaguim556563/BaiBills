"""Builds BaiBills app assets from the owner's brand artwork.

Usage: python3 tools/brand_assets.py BANNER.jpg APP_ICON.jpg
Requires Pillow only. Writes the in-app logo/mascot, Android launcher and
notification icons, and web icons. Originals are kept in design/brand/.
"""

import shutil
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android/app/src/main/res"
BRAND_BLUE = (14, 112, 236)  # sampled from the app icon background


def distance(im, color):
    """Per-pixel max channel distance to [color] (L image)."""
    diff = ImageChops.difference(im, Image.new("RGB", im.size, color))
    r, g, b = diff.split()
    return ImageChops.lighter(ImageChops.lighter(r, g), b)


def cut_out(im, bg, tolerance=60, soft=(28, 90), seeds=(), crop=True):
    """Removes the background connected to the image border."""
    dist = distance(im, bg)
    candidate = dist.point(lambda d: 255 if d < tolerance else 0)
    w, h = im.size
    flood = candidate.copy()
    for x in range(0, w, 4):
        for y in (0, h - 1):
            if flood.getpixel((x, y)) == 255:
                ImageDraw.floodfill(flood, (x, y), 128)
    for y in range(0, h, 4):
        for x in (0, w - 1):
            if flood.getpixel((x, y)) == 255:
                ImageDraw.floodfill(flood, (x, y), 128)
    for seed in seeds:
        if flood.getpixel(seed) == 255:
            ImageDraw.floodfill(flood, seed, 128)
    background = flood.point(lambda v: 255 if v == 128 else 0)
    foreground = ImageChops.invert(background)
    lo, hi = soft
    ramp = dist.point(lambda d: max(0, min(255, int((d - lo) * 255 / (hi - lo)))))
    alpha = ImageChops.lighter(foreground, ramp).filter(ImageFilter.SMOOTH)
    # Replace blue fringe on anti-aliased edges with the dark outline colour.
    fringe = alpha.point(lambda a: 255 if 0 < a < 250 else 0)
    rgb = Image.composite(Image.new("RGB", im.size, (44, 26, 18)), im, fringe)
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out.crop(out.getbbox()) if crop else out


def keep_main_component(im):
    """Drops stray fragments, keeping the shape under the image centre."""
    solid = im.getchannel("A").point(lambda a: 255 if a > 20 else 0)
    w, h = im.size
    seed = next(
        (x, h // 2)
        for x in range(w // 2, w)
        if solid.getpixel((x, h // 2)) == 255
    )
    ImageDraw.floodfill(solid, seed, 128)
    keep = solid.point(lambda v: 255 if v == 128 else 0).filter(ImageFilter.MaxFilter(5))
    out = im.copy()
    out.putalpha(ImageChops.multiply(im.getchannel("A"), keep))
    return out.crop(out.getbbox())


def gradient(size, top, bottom):
    im = Image.new("RGBA", (1, size))
    for y in range(size):
        t = y / (size - 1)
        im.putpixel((0, y), tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)) + (255,))
    return im.resize((size, size))


def rounded_mask(size, radius):
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size * 4 - 1, size * 4 - 1), radius=radius * 4, fill=255
    )
    return mask.resize((size, size), Image.LANCZOS)


def pad_square(im, scale=1.0, background=(0, 0, 0, 0)):
    side = int(max(im.size) / scale)
    canvas = Image.new("RGBA", (side, side), background)
    canvas.alpha_composite(im, ((side - im.width) // 2, (side - im.height) // 2))
    return canvas


def save_sizes(im, sizes, pattern):
    for name, px in sizes.items():
        path = Path(pattern.format(name))
        path.parent.mkdir(parents=True, exist_ok=True)
        im.resize((px, px), Image.LANCZOS).save(path, optimize=True)


def main(banner_path, icon_path):
    design = ROOT / "design/brand"
    design.mkdir(parents=True, exist_ok=True)
    shutil.copy(banner_path, design / "banner.jpg")
    shutil.copy(icon_path, design / "app_icon.jpg")
    brand = ROOT / "assets/brand"
    brand.mkdir(parents=True, exist_ok=True)

    banner = Image.open(banner_path).convert("RGB")
    banner_bg = banner.getpixel((10, 10))

    # Logo tile: house + bell + bill on green.
    cx, cy, half = 151, 447, 92
    logo = banner.crop((cx - half, cy - half, cx + half, cy + half)).resize(
        (384, 384), Image.LANCZOS
    )
    inset = logo.crop((6, 6, 378, 378)).resize((384, 384), Image.LANCZOS)
    tile = inset.convert("RGBA")
    tile.putalpha(rounded_mask(384, 88))
    tile.save(brand / "logo.png", optimize=True)

    # Mascot cut from the blue background.
    mascot = keep_main_component(
        cut_out(banner.crop((700, 170, 1190, 720)), banner_bg)
    )
    mascot.thumbnail((540, 540), Image.LANCZOS)
    mascot.save(brand / "mascot.png", optimize=True)

    # Monochrome notification glyph (white parts of the logo).
    glyph_src = logo.convert("L")
    alpha = glyph_src.point(lambda v: max(0, min(255, (v - 150) * 3)))
    alpha = ImageChops.multiply(alpha, rounded_mask(384, 70))
    glyph = Image.new("RGBA", (384, 384), (255, 255, 255, 0))
    glyph.putalpha(alpha)
    glyph = pad_square(glyph.crop(glyph.getbbox()), scale=0.84)
    save_sizes(
        glyph,
        {"mdpi": 24, "hdpi": 36, "xhdpi": 48, "xxhdpi": 72, "xxxhdpi": 96},
        str(RES / "drawable-{}/ic_stat_baibills.png"),
    )

    # Launcher icon from the app-icon artwork.
    art = Image.open(icon_path).convert("RGB")
    icon = cut_out(art, (255, 255, 255), tolerance=24, soft=(10, 40))
    legacy = pad_square(icon, scale=0.92)
    save_sizes(
        legacy,
        {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192},
        str(RES / "mipmap-{}/ic_launcher.png"),
    )
    # Adaptive icon: the artwork's blue gradient becomes the background layer and
    # the fox, bill, and wordmark sit inside the 66dp safe zone.
    on_blue = Image.new("RGBA", icon.size, (10, 118, 240, 255))
    on_blue.alpha_composite(icon)
    w, h = icon.size
    inner = [
        (int(w * fx), int(h * fy))
        for fx in (0.08, 0.5, 0.92)
        for fy in (0.08, 0.5, 0.92)
        if (fx, fy) != (0.5, 0.5)
    ]
    content = cut_out(
        on_blue.convert("RGB"),
        (10, 118, 240),
        tolerance=58,
        soft=(40, 95),
        seeds=inner,
        crop=False,
    )
    # Drop the artwork's own rounded-square edge.
    square = icon.getchannel("A").filter(ImageFilter.MinFilter(17))
    content.putalpha(ImageChops.multiply(content.getchannel("A"), square))
    content = content.crop(content.getbbox())
    adaptive = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    save_sizes(
        pad_square(content, scale=0.6),
        adaptive,
        str(RES / "mipmap-{}/ic_launcher_foreground.png"),
    )
    save_sizes(
        gradient(432, (30, 142, 248), (0, 96, 222)),
        adaptive,
        str(RES / "mipmap-{}/ic_launcher_background.png"),
    )
    # Android 13 themed icon uses the monochrome logo glyph.
    save_sizes(
        pad_square(glyph.crop(glyph.getbbox()), scale=0.5),
        adaptive,
        str(RES / "drawable-{}/ic_launcher_monochrome.png"),
    )

    web = ROOT / "web"
    legacy.resize((192, 192), Image.LANCZOS).save(web / "icons/Icon-192.png")
    legacy.resize((512, 512), Image.LANCZOS).save(web / "icons/Icon-512.png")
    maskable = pad_square(icon, scale=0.72, background=BRAND_BLUE + (255,))
    maskable.resize((192, 192), Image.LANCZOS).save(web / "icons/Icon-maskable-192.png")
    maskable.resize((512, 512), Image.LANCZOS).save(web / "icons/Icon-maskable-512.png")
    tile.resize((48, 48), Image.LANCZOS).save(web / "favicon.png")
    print("Brand assets written.")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
