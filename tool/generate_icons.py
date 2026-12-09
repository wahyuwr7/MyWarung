"""Generates the Android launcher icons from assets/branding/logo_source.png.

Run from the project root: python3 tool/generate_icons.py
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / 'assets/branding/logo_source.png'
RES = ROOT / 'android/app/src/main/res'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def content(img: Image.Image) -> Image.Image:
    """The logo without the light background card around it."""
    gray = img.convert('L')
    mask = gray.point(lambda v: 255 if v < 200 else 0)
    return img.crop(mask.getbbox())


def place(logo: Image.Image, size: int, fraction: float) -> Image.Image:
    """[logo] centred on a transparent square, its width [fraction] of it."""
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    scale = size * fraction / max(logo.size)
    resized = logo.resize(
        (round(logo.width * scale), round(logo.height * scale)),
        Image.LANCZOS)
    canvas.paste(resized, ((size - resized.width) // 2,
                           (size - resized.height) // 2), resized)
    return canvas


def main() -> None:
    src = Image.open(SOURCE).convert('RGBA')
    logo = content(src)
    # Make the near-white background transparent so it sits on any colour.
    r, g, b, _ = logo.split()
    darkest = ImageChops.darker(r, ImageChops.darker(g, b))
    logo.putalpha(darkest.point(lambda v: 0 if v > 245 else 255))

    for name, factor in DENSITIES.items():
        out = RES / f'mipmap-{name}'
        out.mkdir(parents=True, exist_ok=True)

        # Legacy icon (Android 7): white rounded square with the logo.
        size = round(48 * factor)
        legacy = Image.new('RGBA', (size, size), (0, 0, 0, 0))
        ImageDraw.Draw(legacy).rounded_rectangle(
            (0, 0, size - 1, size - 1), radius=size * 0.22, fill='white')
        legacy.alpha_composite(place(logo, size, 0.78))
        legacy.save(out / 'ic_launcher.png')

        # Adaptive icon foreground (Android 8+): 108dp, logo inside the
        # 66dp safe zone so no launcher mask cuts it.
        fg = place(logo, round(108 * factor), 0.58)
        fg.save(out / 'ic_launcher_foreground.png')

    anydpi = RES / 'mipmap-anydpi-v26'
    anydpi.mkdir(exist_ok=True)
    (anydpi / 'ic_launcher.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android='
        '"http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n')
    (RES / 'values/ic_launcher_background.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <color name="ic_launcher_background">#FFFFFF</color>\n'
        '</resources>\n')


if __name__ == '__main__':
    main()
