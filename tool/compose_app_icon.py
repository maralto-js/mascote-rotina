#!/usr/bin/env python3
"""Gera os ícones do Android a partir do Capi vetorial.

Fonte: design/icone-capi-1024.png (medalhão transparente, renderizado do
CapiPainter). O script compõe o fundo verde, o ícone legado (mipmap-*) e a
camada de frente do ícone adaptativo (Android 8+), com o medalhão dentro da
zona segura de 66 dp.

Uso: python3 tool/compose_app_icon.py
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "design" / "icone-capi-1024.png"
RES = ROOT / "android" / "app" / "src" / "main" / "res"
GREEN = (0x2F, 0x6F, 0x6A, 255)
BASE = 1024


def rounded_square(size: int, radius: int, color) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=color)
    return img


def compose_legacy(capi: Image.Image, scale: float) -> Image.Image:
    canvas = rounded_square(BASE, radius=int(BASE * 0.185), color=GREEN)
    side = int(BASE * scale)
    medal = capi.resize((side, side), Image.LANCZOS)
    offset = (BASE - side) // 2
    canvas.alpha_composite(medal, (offset, offset))
    return canvas


def compose_foreground(capi: Image.Image, scale: float) -> Image.Image:
    canvas = Image.new("RGBA", (BASE, BASE), (0, 0, 0, 0))
    side = int(BASE * scale)
    medal = capi.resize((side, side), Image.LANCZOS)
    offset = (BASE - side) // 2
    canvas.alpha_composite(medal, (offset, offset))
    return canvas


def save(img: Image.Image, path: Path, size: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def main() -> None:
    capi = Image.open(SRC).convert("RGBA")

    # Ícone legado: quadrado arredondado verde com o medalhão a 84%.
    legacy = compose_legacy(capi, 0.84)
    for density, size in {
        "mdpi": 48,
        "hdpi": 72,
        "xhdpi": 96,
        "xxhdpi": 144,
        "xxxhdpi": 192,
    }.items():
        save(legacy, RES / f"mipmap-{density}" / "ic_launcher.png", size)

    # Frente adaptativa: 108 dp de tela, medalhão de 66 dp (zona segura).
    foreground = compose_foreground(capi, 66 / 108)
    for density, size in {
        "mdpi": 108,
        "hdpi": 162,
        "xhdpi": 216,
        "xxhdpi": 324,
        "xxxhdpi": 432,
    }.items():
        save(
            foreground,
            RES / f"mipmap-{density}" / "ic_launcher_foreground.png",
            size,
        )

    preview = Image.new("RGBA", (BASE, BASE), (0, 0, 0, 0))
    mask = Image.new("L", (BASE, BASE), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, BASE - 1, BASE - 1), fill=255)
    preview.paste(compose_legacy(capi, 0.915), (0, 0), mask)
    preview.resize((384, 384), Image.LANCZOS).save(
        ROOT / "design" / "icone-preview.png"
    )
    print("ícones gerados")


if __name__ == "__main__":
    main()
