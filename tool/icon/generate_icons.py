#!/usr/bin/env python3
"""Generate every app icon for piano_app from tool/icon/app_icon_source.jpg.

Run from anywhere (needs Pillow):
    python tool/icon/generate_icons.py

The source is a 1280x1280 square illustration, so every output is a straight
high-quality (Lanczos) downscale: nothing is stretched. The legacy / regular
icons are full-bleed squares. Android 8+ adaptive icons use a 108dp canvas
with the artwork in the central 76dp, so the 72dp visible mask shows the whole
illustration and the face stays inside the 66dp safe zone. Web maskable icons
place the artwork at 80% of the canvas on the sampled hair colour so the
80%-diameter safe circle contains the picture.

Outputs
-------
Android:
  mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png            48/72/96/144/192 (legacy)
  mipmap-*/ic_launcher_foreground.png                            108/162/216/324/432 (adaptive, transparent padding)
  mipmap-anydpi-v26/ic_launcher.xml                              adaptive icon descriptor
  values/ic_launcher_background.xml                              adaptive background colour
Web:
  web/favicon.png (32x32)
  web/icons/Icon-{192,512}.png
  web/icons/Icon-maskable-{192,512}.png
Preview (not shipped):
  tool/icon/preview/legacy_sizes.png, adaptive_mockup.png, maskable_mockup.png
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'tool' / 'icon' / 'app_icon_source.jpg'
RES = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
WEB = ROOT / 'web'
PREVIEW = ROOT / 'tool' / 'icon' / 'preview'

# Sampled from the character's hair in the source illustration.
BG_HEX = '#747EB4'
BG_RGB = (116, 126, 180)
PANEL_BG = (35, 39, 48)

DENSITIES = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0}
LEGACY_DP = 48          # 48dp -> 48/72/96/144/192 px
ADAPTIVE_DP = 108       # adaptive icon canvas in dp
ADAPTIVE_ART_DP = 76    # artwork box inside the adaptive canvas (2dp bleed over the 72dp mask)
WEB_REGULAR = (192, 512)
WEB_MASKABLE = (192, 512)
MASKABLE_RATIO = 0.8    # artwork occupies 80% of the maskable canvas
FAVICON_SIZE = 32       # browser favicon

ADAPTIVE_XML = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@color/ic_launcher_background" />\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
    '</adaptive-icon>\n'
)

COLOR_XML = (
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<resources>\n'
    f'    <color name="ic_launcher_background">{BG_HEX}</color>\n'
    '</resources>\n'
)


def load_source() -> Image.Image:
    if not SRC.exists():
        raise SystemExit(f'source image not found: {SRC}')
    im = Image.open(SRC)
    if im.mode != 'RGB':
        im = im.convert('RGB')
    if im.width != im.height:
        side = min(im.size)
        left = (im.width - side) // 2
        top = (im.height - side) // 2
        im = im.crop((left, top, left + side, top + side))
    return im


def resize(im: Image.Image, size: int) -> Image.Image:
    return im.resize((size, size), Image.Resampling.LANCZOS, reducing_gap=3.0)


def rel(path: Path) -> str:
    return path.relative_to(ROOT).as_posix()


def build_legacy(src: Image.Image) -> None:
    for name, scale in DENSITIES.items():
        size = round(LEGACY_DP * scale)
        out = RES / f'mipmap-{name}' / 'ic_launcher.png'
        out.parent.mkdir(parents=True, exist_ok=True)
        resize(src, size).save(out, optimize=True)
        print(f'legacy   {rel(out):<66} {size}x{size}')


def build_adaptive(src: Image.Image) -> None:
    for name, scale in DENSITIES.items():
        canvas = round(ADAPTIVE_DP * scale)
        art = round(ADAPTIVE_ART_DP * scale)
        page = Image.new('RGBA', (canvas, canvas), (0, 0, 0, 0))
        art_img = resize(src, art).convert('RGBA')
        offset = (canvas - art) // 2
        page.paste(art_img, (offset, offset))
        out = RES / f'mipmap-{name}' / 'ic_launcher_foreground.png'
        out.parent.mkdir(parents=True, exist_ok=True)
        page.save(out, optimize=True)
        print(f'adaptive {rel(out):<66} {canvas}x{canvas} (art {art}px)')

    anydpi = RES / 'mipmap-anydpi-v26'
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / 'ic_launcher.xml').write_text(ADAPTIVE_XML, encoding='utf-8', newline='\n')
    values = RES / 'values' / 'ic_launcher_background.xml'
    values.write_text(COLOR_XML, encoding='utf-8', newline='\n')
    print(f'xml      {rel(anydpi / "ic_launcher.xml")}')
    print(f'color    {rel(values)}  {BG_HEX}')


def build_web(src: Image.Image) -> None:
    (WEB / 'icons').mkdir(parents=True, exist_ok=True)
    resize(src, FAVICON_SIZE).save(WEB / 'favicon.png', optimize=True)
    print(f'web      {"web/favicon.png":<66} {FAVICON_SIZE}x{FAVICON_SIZE}')
    for size in WEB_REGULAR:
        out = WEB / 'icons' / f'Icon-{size}.png'
        resize(src, size).save(out, optimize=True)
        print(f'web      {rel(out):<66} {size}x{size}')
    for size in WEB_MASKABLE:
        art = round(size * MASKABLE_RATIO)
        page = Image.new('RGB', (size, size), BG_RGB)
        offset = (size - art) // 2
        page.paste(resize(src, art), (offset, offset))
        out = WEB / 'icons' / f'Icon-maskable-{size}.png'
        page.save(out, optimize=True)
        print(f'web      {rel(out):<66} {size}x{size} (art {art}px on {BG_HEX})')


def circle_mask(size: int) -> Image.Image:
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size - 1, size - 1), fill=255)
    return mask


def squircle_mask(size: int, power: float = 4.0) -> Image.Image:
    mask = Image.new('L', (size, size), 0)
    px = mask.load()
    center = (size - 1) / 2
    radius = size / 2
    for y in range(size):
        for x in range(size):
            dx = abs(x - center) / radius
            dy = abs(y - center) / radius
            if dx ** power + dy ** power <= 1.0:
                px[x, y] = 255
    return mask


def rounded_mask(size: int, fraction: float = 0.22) -> Image.Image:
    mask = Image.new('L', (size, size), 0)
    radius = round(size * fraction)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=255)
    return mask


def masked(img: Image.Image, mask: Image.Image) -> Image.Image:
    panel = Image.new('RGB', img.size, PANEL_BG)
    panel.paste(img, (0, 0), mask)
    return panel


def strip(images, gap: int = 16, bg=PANEL_BG) -> Image.Image:
    width = sum(i.width for i in images) + gap * (len(images) - 1)
    height = max(i.height for i in images)
    page = Image.new('RGB', (width, height), bg)
    x = 0
    for i in images:
        page.paste(i, (x, (height - i.height) // 2))
        x += i.width + gap
    return page


def build_previews() -> None:
    PREVIEW.mkdir(parents=True, exist_ok=True)

    # 1) Legacy icons at their real pixel sizes, on a dark panel so the square edge is visible.
    legacy = Image.open(RES / 'mipmap-xxxhdpi' / 'ic_launcher.png').convert('RGB')
    mid = Image.open(RES / 'mipmap-xhdpi' / 'ic_launcher.png').convert('RGB')
    small = Image.open(RES / 'mipmap-mdpi' / 'ic_launcher.png').convert('RGB')
    strip([legacy, mid, small]).save(PREVIEW / 'legacy_sizes.png', optimize=True)

    # 2) Android 8+ adaptive icon: crop the central 72dp of the 108dp foreground and composite
    #    on the background colour, then apply circle / squircle / rounded-square masks.
    fg = Image.open(RES / 'mipmap-xxxhdpi' / 'ic_launcher_foreground.png').convert('RGBA')
    canvas = fg.width
    visible = round(canvas * 72 / ADAPTIVE_DP)
    offset = (canvas - visible) // 2
    base = Image.new('RGB', (visible, visible), BG_RGB)
    base.paste(fg.crop((offset, offset, offset + visible, offset + visible)), (0, 0), fg.crop((offset, offset, offset + visible, offset + visible)))
    panels = [masked(base, circle_mask(visible)), masked(base, squircle_mask(visible)), masked(base, rounded_mask(visible))]
    strip(panels).save(PREVIEW / 'adaptive_mockup.png', optimize=True)

    # 3) Web maskable icon under the 80%-diameter safe circle (the maskable art sits in the central 80%).
    mk = Image.open(WEB / 'icons' / 'Icon-maskable-512.png').convert('RGB')
    crop = round(mk.width * 0.8)
    off = (mk.width - crop) // 2
    mk_view = mk.crop((off, off, off + crop, off + crop))
    masked(mk_view, circle_mask(crop)).resize((256, 256), Image.Resampling.LANCZOS).save(PREVIEW / 'maskable_mockup.png', optimize=True)
    print('preview  tool/icon/preview/legacy_sizes.png, adaptive_mockup.png, maskable_mockup.png')


def main() -> None:
    src = load_source()
    print(f'source   {SRC.relative_to(ROOT)}  {src.width}x{src.height}')
    build_legacy(src)
    build_adaptive(src)
    build_web(src)
    build_previews()
    print('done')


if __name__ == '__main__':
    main()
