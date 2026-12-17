#!/usr/bin/env python3
"""Genera todos los íconos y logos de RDesk (MiApp.cl) para todas las plataformas."""

from __future__ import annotations

import glob
import math
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
BG_DARK = (22, 25, 29, 255)      # #16191D
ACCENT = (0, 208, 148, 255)      # #00D094
WHITE = (255, 255, 255, 255)
TEXT_DARK = (22, 25, 29, 255)
MUTED_DARK = (161, 161, 170, 255)  # #A1A1AA
MUTED_LIGHT = (100, 116, 139, 255)

FAVICON_SVG = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 160">
  <rect width="160" height="160" rx="36" fill="#16191D"/>
  <g transform="translate(80 80) scale(.84) translate(-72.5 -45)" fill="none" stroke="#00D094" stroke-width="14" stroke-linecap="round" stroke-linejoin="round">
    <path d="M15 15L45 45L15 75"/>
    <path d="M105 15L130 75"/>
    <circle cx="75" cy="75" r="3" fill="#00D094" stroke-width="10"/>
  </g>
</svg>
"""

LOGO_HEADER_SVG = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 550 150">
  <rect width="550" height="150" rx="16" fill="#16191D"/>
  <g transform="translate(36, 35)">
    <path d="M 15 15 L 45 45 L 15 75" fill="none" stroke="#00D094" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/>
    <circle cx="75" cy="75" r="6.5" fill="#00D094"/>
    <path d="M 105 15 L 130 75" fill="none" stroke="#00D094" stroke-width="11" stroke-linecap="round"/>
  </g>
  <text x="200" y="88" font-family="system-ui, -apple-system, 'Segoe UI', 'Inter', sans-serif" font-size="56" font-weight="800" fill="#FFFFFF" letter-spacing="-1.5">
    R<tspan fill="#00D094">Desk</tspan>
  </text>
  <text x="202" y="118" font-family="system-ui, -apple-system, 'Segoe UI', 'Inter', sans-serif" font-size="13" font-weight="600" fill="#A1A1AA" letter-spacing="3.2">BY MIAPP.CL · SOPORTE REMOTO</text>
</svg>
"""


def _draw_round_segment(
    draw: ImageDraw.ImageDraw,
    p1: tuple[float, float],
    p2: tuple[float, float],
    width: float,
    color: tuple[int, int, int, int],
) -> None:
    """Dibuja un segmento con extremos redondeados exactos."""
    r = width / 2.0
    dx = p2[0] - p1[0]
    dy = p2[1] - p1[1]
    length = math.hypot(dx, dy)
    if length > 0:
        ux = -dy / length * r
        uy = dx / length * r
        poly = [
            (p1[0] + ux, p1[1] + uy),
            (p2[0] + ux, p2[1] + uy),
            (p2[0] - ux, p2[1] - uy),
            (p1[0] - ux, p1[1] - uy),
        ]
        draw.polygon(poly, fill=color)
    for px, py in (p1, p2):
        draw.ellipse((px - r, py - r, px + r, py + r), fill=color)


def render_isotipo(
    size: int,
    *,
    bg_color: tuple[int, int, int, int] | None = BG_DARK,
    fg_color: tuple[int, int, int, int] = ACCENT,
    circular: bool = False,
    padding_ratio: float = 0.0,
    glyph_scale: float = 0.84,
) -> Image.Image:
    """Renderiza el isotipo de MiApp con supersampling 4x."""
    ss = 4
    canvas = size * ss
    img = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    pad = canvas * padding_ratio
    box = (pad, pad, canvas - pad, canvas - pad)
    inner_size = canvas - 2 * pad

    if bg_color is not None:
        if circular:
            draw.ellipse(box, fill=bg_color)
        else:
            radius = inner_size * (36.0 / 160.0)
            draw.rounded_rectangle(box, radius=radius, fill=bg_color)

    # Transformación idéntica a favicon.svg: translate(80 80) scale(glyph_scale) translate(-72.5 -45)
    scale = (inner_size / 160.0) * glyph_scale
    cx = canvas / 2.0
    cy = canvas / 2.0

    def pt(x: float, y: float) -> tuple[float, float]:
        return (cx + (x - 72.5) * scale, cy + (y - 45.0) * scale)

    stroke_w = 14.0 * scale
    _draw_round_segment(draw, pt(15, 15), pt(45, 45), stroke_w, fg_color)
    _draw_round_segment(draw, pt(45, 45), pt(15, 75), stroke_w, fg_color)
    _draw_round_segment(draw, pt(105, 15), pt(130, 75), stroke_w, fg_color)

    dot_c = pt(75, 75)
    dot_r = 8.0 * scale
    draw.ellipse(
        (dot_c[0] - dot_r, dot_c[1] - dot_r, dot_c[0] + dot_r, dot_c[1] + dot_r),
        fill=fg_color,
    )

    return img.resize((size, size), Image.Resampling.LANCZOS)


def _load_font(names: list[str], size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    fonts_dir = Path(r"C:\Windows\Fonts")
    for name in names:
        candidate = fonts_dir / name
        if candidate.exists():
            return ImageFont.truetype(str(candidate), size)
    return ImageFont.load_default()


def render_banner_logo(dark_mode: bool, width: int = 470, height: int = 120) -> Image.Image:
    """Genera logo horizontal RDesk by MiApp.cl optimizado para fondo claro u oscuro."""
    ss = 2
    w, h = width * ss, height * ss
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Ícono izquierdo
    icon_size = int(h * 0.78)
    icon_y = (h - icon_size) // 2
    icon_x = int(h * 0.14)
    icon = render_isotipo(icon_size, bg_color=BG_DARK, fg_color=ACCENT)
    img.alpha_composite(icon, (icon_x, icon_y))

    title_font = _load_font(["segoeuib.ttf", "arialbd.ttf"], int(h * 0.44))
    sub_font = _load_font(["seguisb.ttf", "segoeui.ttf"], int(h * 0.16))

    text_x = icon_x + icon_size + int(h * 0.20)
    title_y = int(h * 0.14)
    primary_text = WHITE if dark_mode else TEXT_DARK
    sub_text = MUTED_DARK if dark_mode else MUTED_LIGHT

    draw.text((text_x, title_y), "R", font=title_font, fill=primary_text)
    r_bbox = draw.textbbox((text_x, title_y), "R", font=title_font)
    draw.text((r_bbox[2] - 2, title_y), "Desk", font=title_font, fill=ACCENT)

    sub_y = int(h * 0.66)
    draw.text((text_x + 2, sub_y), "BY MIAPP.CL · SOPORTE REMOTO", font=sub_font, fill=sub_text)

    return img.resize((width, height), Image.Resampling.LANCZOS)


def main() -> None:
    print("Generando activos gráficos de RDesk (MiApp.cl)...")

    # 1. SVGs de marca
    (ROOT / "res" / "logo.svg").write_text(FAVICON_SVG, encoding="utf-8")
    (ROOT / "res" / "scalable.svg").write_text(FAVICON_SVG, encoding="utf-8")
    (ROOT / "res" / "logo-header.svg").write_text(LOGO_HEADER_SVG, encoding="utf-8")
    (ROOT / "flutter" / "assets" / "icon.svg").write_text(FAVICON_SVG, encoding="utf-8")

    # 2. Íconos principales en res/
    icon_1024 = render_isotipo(1024)
    icon_1024.save(ROOT / "res" / "icon.png")
    for sz, fname in [
        (32, "32x32.png"),
        (64, "64x64.png"),
        (128, "128x128.png"),
        (256, "128x128@2x.png"),
    ]:
        render_isotipo(sz).save(ROOT / "res" / fname)

    # macOS icon (ligero margen squircle estándar)
    mac_icon = render_isotipo(1024, padding_ratio=0.08)
    mac_icon.save(ROOT / "res" / "mac-icon.png")

    # macOS tray icons (monocromáticos template)
    render_isotipo(60, bg_color=None, fg_color=(24, 24, 27, 255), glyph_scale=0.95).save(
        ROOT / "res" / "mac-tray-dark-x2.png"
    )
    render_isotipo(48, bg_color=None, fg_color=WHITE, glyph_scale=0.95).save(
        ROOT / "res" / "mac-tray-light-x2.png"
    )

    # Windows .ico multi-resolución
    ico_sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    for target in [
        ROOT / "res" / "icon.ico",
        ROOT / "res" / "tray-icon.ico",
        ROOT / "flutter" / "windows" / "runner" / "resources" / "app_icon.ico",
    ]:
        icon_1024.save(target, format="ICO", sizes=ico_sizes)

    # macOS .icns
    icns_path = ROOT / "flutter" / "macos" / "Runner" / "AppIcon.icns"
    if icns_path.parent.exists():
        mac_icon.save(icns_path, format="ICNS")

    # 3. Activos Flutter (logo + icon)
    render_isotipo(256).save(ROOT / "flutter" / "assets" / "icon.png")
    render_banner_logo(dark_mode=True).save(ROOT / "flutter" / "assets" / "logo_dark.png")
    render_banner_logo(dark_mode=False).save(ROOT / "flutter" / "assets" / "logo_light.png")
    render_banner_logo(dark_mode=False).save(ROOT / "flutter" / "assets" / "logo.png")

    # 4. Android mipmaps (respetando el tamaño exacto de cada archivo existente)
    mipmap_glob = str(ROOT / "flutter" / "android" / "app" / "src" / "main" / "res" / "mipmap-*" / "*.png")
    android_count = 0
    for path_str in sorted(glob.glob(mipmap_glob)):
        p = Path(path_str)
        with Image.open(p) as existing:
            sz = existing.size[0]
        if p.name == "ic_launcher_round.png":
            out = render_isotipo(sz, circular=True)
        elif p.name == "ic_launcher_foreground.png":
            out = render_isotipo(sz, bg_color=None, fg_color=ACCENT, padding_ratio=0.18)
        elif p.name == "ic_stat_logo.png":
            out = render_isotipo(sz, bg_color=None, fg_color=WHITE, glyph_scale=0.92)
        else:
            out = render_isotipo(sz)
        out.save(p)
        android_count += 1

    print(f"Activos generados correctamente (incluidos {android_count} mipmaps Android).")


if __name__ == "__main__":
    main()
