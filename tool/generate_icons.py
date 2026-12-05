#!/usr/bin/env python3
"""Generate Sundial launcher assets from the approved Penpot exports.

Sources live in branding/exports/. The approved 1024 px boards are used for
legacy icons, Linux and in-app previews. Adaptive background/foreground layers
are exported from dedicated Penpot layer boards. The Android 13 monochrome
layer is a simplified dial, fin and sun glyph drawn here, matching the old
monochrome treatment without a second hand-maintained Penpot board.

Run from the repository root:
    python3 tool/generate_icons.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
EXPORTS = ROOT / "branding/exports"
RES = ROOT / "android/app/src/main/res"
LINUX_ICONS = ROOT / "assets/icons/linux/hicolor"
FLUTTER_ICONS = ROOT / "assets/icons"

DENSITIES = {
    "mdpi": 1.0,
    "hdpi": 1.5,
    "xhdpi": 2.0,
    "xxhdpi": 3.0,
    "xxxhdpi": 4.0,
}
LEGACY_SIZES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
ADAPTIVE_SIZES = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
LINUX_SIZES = [16, 24, 32, 48, 64, 128, 256, 512]
APP_ID = "app.sundial.Sundial"

# The mark is taller than the previous artwork. At 0.70 the dial, gnomon and
# sun/moon stay inside the 66 dp circular safe zone of the 108 dp adaptive
# canvas, while the background remains full-bleed.
ADAPTIVE_FOREGROUND_SCALE = 0.70

VARIANTS = {
    "azure_noon": {
        "master": "penpot-azure-noon.png",
        "background": "export-azure-noon-background.png",
        "foreground": "export-azure-noon-foreground.png",
        "linux_name": APP_ID,
    },
    "midnight_meridian": {
        "master": "penpot-midnight-meridian.png",
        "background": "export-midnight-meridian-background.png",
        "foreground": "export-midnight-meridian-foreground.png",
        "linux_name": f"{APP_ID}.midnight",
    },
}


def load(name: str) -> Image.Image:
    return Image.open(EXPORTS / name).convert("RGBA")


def save(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, "PNG", optimize=True)


def resized(img: Image.Image, size: int) -> Image.Image:
    return img.resize((size, size), Image.Resampling.LANCZOS)


def centered_scale(img: Image.Image, scale: float) -> Image.Image:
    side = int(round(1024 * scale))
    offset = (1024 - side) // 2
    canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    canvas.alpha_composite(resized(img, side), (offset, offset))
    return canvas


def circular(img: Image.Image, size: int) -> Image.Image:
    square = resized(img, size)
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
    mask = mask.resize((size, size), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(square, (0, 0), mask)
    return out


def monochrome_glyph() -> Image.Image:
    """Simplified dial, fin and sun silhouette for Android 13 themed icons."""
    out = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    draw = ImageDraw.Draw(out)
    draw.ellipse((112, 312, 912, 932), outline=(255, 255, 255, 255), width=16)
    draw.polygon([(258, 86), (520, 626), (300, 590)], fill=(255, 255, 255, 255))
    draw.ellipse((620, 226, 876, 482), fill=(255, 255, 255, 255))
    return out


def adaptive_xml(background: str, foreground: str, monochrome: bool) -> str:
    mono = '\n    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />' if monochrome else ""
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        f'    <background android:drawable="@drawable/{background}" />\n'
        f'    <foreground android:drawable="@drawable/{foreground}" />{mono}\n'
        '</adaptive-icon>\n'
    )


def main() -> None:
    full = {key: load(spec["master"]) for key, spec in VARIANTS.items()}
    backgrounds = {key: load(spec["background"]) for key, spec in VARIANTS.items()}
    foregrounds = {
        key: centered_scale(load(spec["foreground"]), ADAPTIVE_FOREGROUND_SCALE)
        for key, spec in VARIANTS.items()
    }
    monochrome = centered_scale(monochrome_glyph(), ADAPTIVE_FOREGROUND_SCALE)

    for variant in VARIANTS:
        for density, legacy_size in LEGACY_SIZES.items():
            folder = RES / f"mipmap-{density}"
            save(resized(full[variant], legacy_size), folder / f"ic_launcher_{variant}.png")
            save(circular(full[variant], legacy_size), folder / f"ic_launcher_{variant}_round.png")
        for density, adaptive_size in ADAPTIVE_SIZES.items():
            folder = RES / f"drawable-{density}"
            save(resized(backgrounds[variant], adaptive_size), folder / f"ic_launcher_{variant}_background.png")
            save(resized(foregrounds[variant], adaptive_size), folder / f"ic_launcher_{variant}_foreground.png")
        for version in (26, 33):
            folder = RES / f"mipmap-anydpi-v{version}"
            folder.mkdir(parents=True, exist_ok=True)
            body = adaptive_xml(
                f"ic_launcher_{variant}_background",
                f"ic_launcher_{variant}_foreground",
                version >= 33,
            )
            (folder / f"ic_launcher_{variant}.xml").write_text(body, encoding="utf-8")
            (folder / f"ic_launcher_{variant}_round.xml").write_text(body, encoding="utf-8")

    for density, adaptive_size in ADAPTIVE_SIZES.items():
        save(resized(monochrome, adaptive_size), RES / f"drawable-{density}/ic_launcher_monochrome.png")

    for variant in VARIANTS:
        save(resized(full[variant], 256), FLUTTER_ICONS / f"icon_{variant}.png")

    for size in LINUX_SIZES:
        for variant, spec in VARIANTS.items():
            target = LINUX_ICONS / f"{size}x{size}/apps/{spec['linux_name']}.png"
            save(resized(full[variant], size), target)

    # Circular adaptive previews: the actual launcher mask is the useful check.
    for variant in VARIANTS:
        composite = Image.alpha_composite(backgrounds[variant], foregrounds[variant])
        preview = circular(composite, 512)
        canvas = Image.new("RGB", (600, 600), (20, 30, 38))
        canvas.paste(preview, (44, 44), preview)
        canvas.save(EXPORTS / f"adaptive-{variant.replace('_', '-')}-preview.png", "PNG", optimize=True)

    desktop = ROOT / "linux/packaging" / f"{APP_ID}.desktop"
    desktop.parent.mkdir(parents=True, exist_ok=True)
    desktop.write_text(
        "[Desktop Entry]\n"
        "Type=Application\n"
        "Name=Sundial\n"
        "GenericName=Planner\n"
        "Comment=A local-first planner for life, work and home.\n"
        "Exec=sundial\n"
        f"Icon={APP_ID}\n"
        "Terminal=false\n"
        "Categories=Office;ProjectManagement;\n"
        f"StartupWMClass={APP_ID}\n",
        encoding="utf-8",
    )

    print("Generated Android, Linux and in-app icon assets.")
    print("Adaptive foreground scale:", ADAPTIVE_FOREGROUND_SCALE)


if __name__ == "__main__":
    main()
