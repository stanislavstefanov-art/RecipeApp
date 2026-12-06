"""Sanity checks for the generated launcher-icon PNGs (run after render-icons.ps1).

    python tool/icon/verify_icons.py [preview_dir]

Android crops an adaptive icon to the central 72 dp of its 108 dp canvas (a circle on many launchers) and only
guarantees the central 66 dp is always visible, so artwork must stay inside that. This measures the rendered pixels
instead of trusting the eye. With preview_dir it also writes a contact sheet of the icon as launchers will draw it.
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ICON_DIR = Path(__file__).resolve().parent.parent.parent / "assets" / "icon"
SIZE = 1024
CANVAS_DP = 108
SAFE_RADIUS = SIZE * (66 / CANVAS_DP) / 2      # always visible
VISIBLE_RADIUS = SIZE * (72 / CANVAS_DP) / 2   # the most any mask shows

failures = []


def check(ok, message):
    print(("ok   " if ok else "FAIL ") + message)
    if not ok:
        failures.append(message)


def load(name):
    return Image.open(ICON_DIR / name).convert("RGBA")


def max_radius(image, alpha_min=16):
    """Distance of the farthest visibly-opaque pixel from the centre."""
    cx = cy = SIZE / 2
    farthest = 0.0
    alpha = image.getchannel("A")
    width, height = image.size
    px = alpha.load()
    for y in range(height):
        for x in range(width):
            if px[x, y] >= alpha_min:
                d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
                if d > farthest:
                    farthest = d
    return farthest


def fully_opaque(image):
    return image.getchannel("A").getextrema()[0] == 255


images = {n: load(n) for n in ("icon.png", "icon_background.png", "icon_foreground.png", "icon_monochrome.png")}

for name, image in images.items():
    check(image.size == (SIZE, SIZE), f"{name} is {SIZE}x{SIZE} (got {image.size[0]}x{image.size[1]})")

check(fully_opaque(images["icon.png"]), "icon.png is fully opaque (legacy square icon)")
check(fully_opaque(images["icon_background.png"]), "icon_background.png is fully opaque")

for name in ("icon_foreground.png", "icon_monochrome.png"):
    image = images[name]
    alpha_min, _ = image.getchannel("A").getextrema()
    check(alpha_min == 0, f"{name} has a transparent background")
    farthest = max_radius(image)
    check(
        farthest <= VISIBLE_RADIUS,
        f"{name}: artwork stays inside the 72 dp window (farthest {farthest:.0f}px <= {VISIBLE_RADIUS:.0f}px)",
    )
    note = "inside" if farthest <= SAFE_RADIUS else f"{farthest - SAFE_RADIUS:.0f}px beyond"
    print(f"     {name}: relative to the always-visible 66 dp circle ({SAFE_RADIUS:.0f}px): {note}")

mono = images["icon_monochrome.png"]
mono_px = mono.load()
colours = {mono_px[x, y][:3] for y in range(SIZE) for x in range(SIZE) if mono_px[x, y][3] >= 16}
check(colours == {(255, 255, 255)}, f"icon_monochrome.png uses one colour (white); found {len(colours)} colour(s)")
holes = sum(1 for y in range(300, 724) for x in range(300, 724) if mono_px[x, y][3] < 16)
check(holes > 500, f"icon_monochrome.png has knocked-out details (folds / utensils): {holes} transparent px in the centre")


def launcher_preview(background, foreground, mask):
    """What a launcher draws: background + foreground, cropped to the central 72 dp, then masked."""
    base = Image.alpha_composite(background, foreground)
    margin = round(SIZE * (CANVAS_DP - 72) / 2 / CANVAS_DP)
    crop = base.crop((margin, margin, SIZE - margin, SIZE - margin)).resize((256, 256), Image.LANCZOS)
    layer = Image.new("L", (256, 256), 0)
    d = ImageDraw.Draw(layer)
    if mask == "circle":
        d.ellipse((0, 0, 255, 255), fill=255)
    else:
        d.rounded_rectangle((0, 0, 255, 255), radius=72, fill=255)
    out = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    out.paste(crop, (0, 0), layer)
    return out


if len(sys.argv) > 1:
    preview_dir = Path(sys.argv[1])
    preview_dir.mkdir(parents=True, exist_ok=True)
    bg, fg = images["icon_background.png"], images["icon_foreground.png"]
    sheet = Image.new("RGBA", (256 * 3 + 80, 256 + 150), (244, 241, 234, 255))
    sheet.alpha_composite(launcher_preview(bg, fg, "circle"), (20, 20))
    sheet.alpha_composite(launcher_preview(bg, fg, "squircle"), (20 + 256 + 20, 20))
    themed_bg = Image.new("RGBA", (SIZE, SIZE), (214, 224, 255, 255))
    tint = Image.new("RGBA", (SIZE, SIZE), (30, 58, 138, 255))
    themed_fg = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    themed_fg.paste(tint, (0, 0), mono.getchannel("A"))
    sheet.alpha_composite(launcher_preview(themed_bg, themed_fg, "circle"), (20 + (256 + 20) * 2, 20))
    small = launcher_preview(bg, fg, "circle").resize((48, 48), Image.LANCZOS)
    sheet.alpha_composite(small, (20, 256 + 50))
    sheet.alpha_composite(launcher_preview(bg, fg, "circle").resize((96, 96), Image.LANCZOS), (100, 256 + 30))
    sheet.save(preview_dir / "launcher-preview.png")
    print(f"preview written to {preview_dir / 'launcher-preview.png'}")

print()
if failures:
    print(f"{len(failures)} check(s) failed")
    sys.exit(1)
print("all checks passed")
