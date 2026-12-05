"""Compose App Store creative assets: header, search results, universal.

Specs (Apple):
  Header     21:9  3840x1646  safe 1646x661 @ (1097, 493)
  Search      3:2  3840x2560  safe 2168x1030 @ (836, 765)
  Universal  16:9  5244x2950  safe 1402x962 @ (1921, 660)  PNG only
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "store" / "ios_creative"
OUT.mkdir(parents=True, exist_ok=True)

ICON = ROOT / "assets" / "brand" / "app_icon.png"
MAP_SHOT = ROOT / "assets" / "store" / "ios" / "01_map.png"
# Prefer raw capture for cleaner UI if marketing frame is too busy
MAP_RAW = ROOT / "assets" / "iOS" / "IMG_0686.PNG"
DISCONNECT = ROOT / "assets" / "iOS" / "IMG_0693.PNG"

INK = (21, 32, 40)
TEAL = (15, 118, 110)
TEAL_DEEP = (8, 70, 66)
TEAL_SOFT = (204, 251, 241)
LINE = (45, 212, 191)
PAPER = (247, 250, 252)
SLATE = (74, 91, 102)
COPPER = (180, 83, 9)

FONT_BLACK = "/System/Library/Fonts/ヒラギノ角ゴシック W8.ttc"
FONT_BOLD = "/System/Library/Fonts/ヒラギノ角ゴシック W7.ttc"
FONT_MED = "/System/Library/Fonts/ヒラギノ角ゴシック W5.ttc"
FONT_REG = "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"

TAGLINE = "ケーブルのつながりを、マップで残す。"
SUB = "出力・ケーブル・入力をひと目で整理"


def font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(path, size=size, index=0)


def atmosphere(size: tuple[int, int], deep: bool = False) -> Image.Image:
    w, h = size
    base = TEAL_DEEP if deep else (226, 242, 240)
    layer = Image.new("RGBA", size, (*base, 255))
    draw = ImageDraw.Draw(layer, "RGBA")

    orbs = [
        (-w * 0.15, -h * 0.2, w * 0.7, h * 0.7, (*LINE, 70 if deep else 50)),
        (w * 0.45, -h * 0.1, w * 0.75, h * 0.8, (*TEAL_SOFT, 100 if not deep else 45)),
        (-w * 0.05, h * 0.35, w * 0.7, h * 0.9, (*(TEAL if deep else (160, 220, 210)), 80)),
        (w * 0.55, h * 0.45, w * 0.7, h * 0.8, (*LINE, 40)),
    ]
    for x0, y0, ww, hh, fill in orbs:
        draw.ellipse((x0, y0, x0 + ww, y0 + hh), fill=fill)

    # Cable arcs
    arc = (*LINE, 55) if deep else (*TEAL, 45)
    for i in range(3):
        draw.arc(
            (-w * 0.2 + i * 80, h * 0.25 + i * 40, w * 1.1, h * 1.15 + i * 30),
            start=200,
            end=340,
            fill=arc,
            width=max(8, w // 400),
        )

    # Soft dot grid (brand echo)
    dots = Image.new("RGBA", size, (0, 0, 0, 0))
    ddraw = ImageDraw.Draw(dots)
    step = max(28, w // 80)
    dot_c = (255, 255, 255, 28) if deep else (15, 118, 110, 22)
    for y in range(0, h, step):
        for x in range(0, w, step):
            ddraw.ellipse((x, y, x + 3, y + 3), fill=dot_c)

    blurred = layer.filter(ImageFilter.GaussianBlur(radius=max(24, w // 120)))
    out = Image.alpha_composite(blurred, dots)
    return out.convert("RGB")


def rounded_mask(size: tuple[int, int], radius: int) -> Image.Image:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return mask


def phone_frame(src: Image.Image, max_h: int, max_w: int | None = None) -> Image.Image:
    img = src.convert("RGBA")
    scale = max_h / img.height
    if max_w is not None:
        scale = min(scale, max_w / img.width)
    img = img.resize((max(1, int(img.width * scale)), max(1, int(img.height * scale))), Image.Resampling.LANCZOS)

    pad = max(10, img.width // 40)
    radius = max(36, img.width // 12)
    fw, fh = img.width + pad * 2, img.height + pad * 2
    frame = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(frame)
    draw.rounded_rectangle((0, 0, fw - 1, fh - 1), radius=radius, fill=(18, 28, 34, 255))
    draw.rounded_rectangle((3, 3, fw - 4, fh - 4), radius=radius - 3, fill=(245, 248, 250, 255))
    screen = Image.new("RGBA", img.size, (0, 0, 0, 0))
    screen.paste(img, (0, 0), rounded_mask(img.size, radius - pad))
    frame.paste(screen, (pad, pad), screen)
    return frame


def shadow_for(size: tuple[int, int], radius: int = 48) -> Image.Image:
    sh = Image.new("RGBA", (size[0] + 160, size[1] + 160), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(
        (50, 60, 50 + size[0], 60 + size[1]),
        radius=radius,
        fill=(8, 30, 34, 100),
    )
    return sh.filter(ImageFilter.GaussianBlur(radius=36))


def load_icon(size: int) -> Image.Image:
    icon = Image.open(ICON).convert("RGBA")
    icon = icon.resize((size, size), Image.Resampling.LANCZOS)
    mask = rounded_mask((size, size), radius=size // 4)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(icon, (0, 0), mask)
    return out


def draw_brand_block(
    canvas: Image.Image,
    *,
    x: int,
    y: int,
    max_w: int,
    title_size: int,
    tag_size: int,
    sub_size: int,
    light: bool,
    with_icon: bool = True,
) -> None:
    rgba = canvas.convert("RGBA")
    draw = ImageDraw.Draw(rgba)
    title_c = PAPER if light else INK
    tag_c = TEAL_SOFT if light else TEAL
    sub_c = (200, 230, 226) if light else SLATE

    cx = x
    cy = y
    if with_icon:
        icon_s = max(72, title_size)
        icon = load_icon(icon_s)
        # soft plate behind icon
        plate = Image.new("RGBA", (icon_s + 24, icon_s + 24), (0, 0, 0, 0))
        ImageDraw.Draw(plate).rounded_rectangle(
            (0, 0, icon_s + 23, icon_s + 23),
            radius=icon_s // 3,
            fill=(255, 255, 255, 230) if not light else (255, 255, 255, 40),
        )
        rgba.alpha_composite(plate, (cx, cy))
        rgba.alpha_composite(icon, (cx + 12, cy + 12))
        cy += icon_s + 40

    draw = ImageDraw.Draw(rgba)
    draw.text((cx, cy), "PlugMap", font=font(FONT_BLACK, title_size), fill=title_c)
    cy += int(title_size * 1.25)
    draw.text((cx, cy), TAGLINE, font=font(FONT_BOLD, tag_size), fill=tag_c)
    cy += int(tag_size * 1.45)
    draw.text((cx, cy), SUB, font=font(FONT_MED, sub_size), fill=sub_c)

    # Accent bar
    bar = LINE if light else TEAL
    draw.rounded_rectangle((cx, cy + int(sub_size * 1.5), cx + 120, cy + int(sub_size * 1.5) + 10), radius=5, fill=bar)

    canvas.paste(rgba.convert("RGB"))


def compose_header() -> Path:
    """21:9 product page header."""
    w, h = 3840, 1646
    safe = (1097, 493, 1097 + 1646, 493 + 661)  # l,t,r,b

    canvas = atmosphere((w, h), deep=True)
    rgba = canvas.convert("RGBA")

    # Phone from raw map — sits to the right, partially in/out of safe
    shot = Image.open(MAP_RAW if MAP_RAW.exists() else MAP_SHOT)
    phone = phone_frame(shot, max_h=int(h * 1.15), max_w=int(w * 0.38))
    # Crop bottom overflow softly by placement
    px = w - phone.width - 180
    py = h - phone.height + 80  # hang slightly off bottom (aux area)
    rgba.alpha_composite(shadow_for(phone.size), (px - 50, py - 40))
    rgba.alpha_composite(phone, (px, py))

    # Second smaller phone (disconnect) for depth
    shot2 = Image.open(DISCONNECT if DISCONNECT.exists() else shot)
    phone2 = phone_frame(shot2, max_h=int(h * 0.85), max_w=int(w * 0.28))
    phone2 = phone2.rotate(8, resample=Image.Resampling.BICUBIC, expand=True)
    px2 = px - int(phone2.width * 0.55)
    py2 = h - phone2.height + 40
    rgba.alpha_composite(phone2, (px2, py2))

    canvas = rgba.convert("RGB")
    # Brand in safe area (left-center of safe)
    draw_brand_block(
        canvas,
        x=safe[0] + 40,
        y=safe[1] + 40,
        max_w=safe[2] - safe[0] - 80,
        title_size=120,
        tag_size=52,
        sub_size=40,
        light=True,
        with_icon=True,
    )

    out = OUT / "header_3840x1646.png"
    canvas.save(out, optimize=True)
    print(f"saved {out.name} {canvas.size}")
    return out


def compose_search() -> Path:
    """3:2 search results asset (max size)."""
    w, h = 3840, 2560
    safe = (836, 765, 836 + 2168, 765 + 1030)

    canvas = atmosphere((w, h), deep=False)
    rgba = canvas.convert("RGBA")

    # Large phone centered toward safe area
    shot = Image.open(MAP_RAW if MAP_RAW.exists() else MAP_SHOT)
    phone = phone_frame(shot, max_h=int(h * 0.92), max_w=int(w * 0.42))
    px = w - phone.width - 220
    py = (h - phone.height) // 2 + 40
    rgba.alpha_composite(shadow_for(phone.size), (px - 50, py - 40))
    rgba.alpha_composite(phone, (px, py))

    canvas = rgba.convert("RGB")
    draw_brand_block(
        canvas,
        x=safe[0] + 60,
        y=safe[1] + 80,
        max_w=safe[2] - safe[0] - 200,
        title_size=140,
        tag_size=58,
        sub_size=44,
        light=False,
        with_icon=True,
    )

    out = OUT / "search_3840x2560.png"
    canvas.save(out, optimize=True)
    print(f"saved {out.name} {canvas.size}")
    return out


def compose_universal() -> Path:
    """16:9 universal — key art strictly in tiny safe area."""
    w, h = 5244, 2950
    safe = (1921, 660, 1921 + 1402, 660 + 962)

    canvas = atmosphere((w, h), deep=True)
    rgba = canvas.convert("RGBA")

    # Decorative phones in auxiliary area (outside safe) — can be cropped
    shot = Image.open(MAP_RAW if MAP_RAW.exists() else MAP_SHOT)
    phone = phone_frame(shot, max_h=int(h * 0.95), max_w=int(w * 0.28))
    px = w - phone.width - 260
    py = h - phone.height + 120
    rgba.alpha_composite(shadow_for(phone.size), (px - 50, py - 40))
    rgba.alpha_composite(phone, (px, py))

    phone2 = phone_frame(Image.open(DISCONNECT if DISCONNECT.exists() else shot), max_h=int(h * 0.7))
    phone2 = phone2.rotate(-7, resample=Image.Resampling.BICUBIC, expand=True)
    rgba.alpha_composite(phone2, (180, h - phone2.height + 80))

    canvas = rgba.convert("RGB")
    # Compact brand block entirely inside safe area
    draw_brand_block(
        canvas,
        x=safe[0] + 48,
        y=safe[1] + 36,
        max_w=safe[2] - safe[0] - 96,
        title_size=96,
        tag_size=40,
        sub_size=32,
        light=True,
        with_icon=True,
    )

    out = OUT / "universal_5244x2950.png"
    # Ensure no alpha
    canvas.convert("RGB").save(out, optimize=True)
    print(f"saved {out.name} {canvas.size}")
    return out


def main() -> None:
    compose_header()
    compose_search()
    compose_universal()


if __name__ == "__main__":
    main()
