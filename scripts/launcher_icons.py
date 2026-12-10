# /// script
# dependencies = ["pillow"]
# ///
"""Android launcher icons from site/icon.svg, so the installed icon matches the Play listing icon.

  uv run scripts/launcher_icons.py

Writes app/android/app/src/main/res/:
  mipmap-<dpi>/ic_launcher.png             legacy icon (Android < 8): the rounded green square
  mipmap-<dpi>/ic_launcher_foreground.png  adaptive foreground: the white house on transparent
  mipmap-anydpi-v26/ic_launcher.xml        adaptive icon: green background, house foreground,
                                           house as the monochrome (themed) layer
  values/ic_launcher_background.xml        the green
Needs rsvg-convert (librsvg).
"""
import io
import re
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "app/android/app/src/main/res"
SVG = (ROOT / "site/icon.svg").read_text()
GREEN = re.search(r'<rect width="32"[^>]*fill="(#[0-9A-Fa-f]{6})"', SVG).group(1)
DPI = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def render(svg: str, size: int) -> Image.Image:
    with tempfile.NamedTemporaryFile(suffix=".svg") as t:
        t.write(svg.encode())
        t.flush()
        png = subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), t.name],
                             check=True, capture_output=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def main() -> None:
    house_svg = re.sub(r'<rect width="32"[^>]*/>', "", SVG)
    for name, k in DPI.items():
        d = RES / f"mipmap-{name}"
        d.mkdir(exist_ok=True)
        render(SVG, round(48 * k)).save(d / "ic_launcher.png")
        # Adaptive layers are 108dp; launchers mask to a shape within the middle 72dp (the safe
        # zone), so the icon's 32-unit square maps onto those 72dp and the house sits well inside.
        canvas, inner = round(108 * k), round(72 * k)
        fg = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
        off = (canvas - inner) // 2
        fg.alpha_composite(render(house_svg, inner), (off, off))
        fg.save(d / "ic_launcher_foreground.png")
    any26 = RES / "mipmap-anydpi-v26"
    any26.mkdir(exist_ok=True)
    (any26 / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n')
    (RES / "values/ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        f'    <color name="ic_launcher_background">{GREEN}</color>\n</resources>\n')
    print(f"launcher icons written under {RES.relative_to(ROOT)} (background {GREEN})")


if __name__ == "__main__":
    main()
