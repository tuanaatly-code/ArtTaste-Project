"""Build ArtTaste launcher assets from the supplied master PNG.

The app does not depend on Pillow. This is a local asset build step using the
workspace's bundled Pillow environment. The supplied PNG is the design source;
this script only scales it for platform requirements.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSET_DIR = ROOT / "app" / "assets" / "branding"
SOURCE = ASSET_DIR / "arttaste_gallery_icon_1254.png"
ANDROID_RES = ROOT / "app" / "android" / "app" / "src" / "main" / "res"
IOS_ICONS = (
    ROOT / "app" / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
)


def source_image() -> Image.Image:
    if not SOURCE.exists():
        raise FileNotFoundError(f"Missing supplied icon source: {SOURCE}")
    with Image.open(SOURCE) as image:
        return image.convert("RGB")


def write_png(image: Image.Image, path: Path, *, rgb: bool = True) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    output = image.convert("RGB") if rgb else image.convert("RGBA")
    output.save(path, "PNG", optimize=True)


def adaptive_foreground(source: Image.Image, size: int) -> Image.Image:
    """Center the supplied design inside Android's adaptive-icon safe zone."""
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    inset = round(size * 0.09)
    inner = source.convert("RGBA").resize(
        (size - inset * 2, size - inset * 2),
        Image.Resampling.LANCZOS,
    )
    canvas.alpha_composite(inner, (inset, inset))
    return canvas


def main() -> None:
    source = source_image()
    ASSET_DIR.mkdir(parents=True, exist_ok=True)

    write_png(
        source.resize((1024, 1024), Image.Resampling.LANCZOS),
        ASSET_DIR / "arttaste_icon_1024.png",
    )
    write_png(
        source.resize((512, 512), Image.Resampling.LANCZOS),
        ASSET_DIR / "arttaste_icon_512.png",
    )
    # Adaptive foreground keeps the supplied design centered with a safe
    # margin; the cream background matches the artwork's outer field.
    write_png(
        adaptive_foreground(source, 432),
        ASSET_DIR / "arttaste_foreground_432.png",
        rgb=False,
    )

    android_sizes = {
        "mdpi": 48,
        "hdpi": 72,
        "xhdpi": 96,
        "xxhdpi": 144,
        "xxxhdpi": 192,
    }
    for density, size in android_sizes.items():
        write_png(
            source.resize((size, size), Image.Resampling.LANCZOS),
            ANDROID_RES / f"mipmap-{density}" / "ic_launcher.png",
        )

    adaptive_sizes = {
        "mdpi": 108,
        "hdpi": 162,
        "xhdpi": 216,
        "xxhdpi": 324,
        "xxxhdpi": 432,
    }
    for density, size in adaptive_sizes.items():
        write_png(
            adaptive_foreground(source, size),
            ANDROID_RES / f"mipmap-{density}" / "ic_launcher_foreground.png",
            rgb=False,
        )

    ios_sizes = {
        "Icon-App-20x20@1x.png": 20,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-1024x1024@1x.png": 1024,
    }
    for name, size in ios_sizes.items():
        write_png(
            source.resize((size, size), Image.Resampling.LANCZOS),
            IOS_ICONS / name,
        )

    print(f"Built ArtTaste launcher assets from {SOURCE.name}")


if __name__ == "__main__":
    main()
