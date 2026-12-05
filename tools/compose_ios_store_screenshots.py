"""Compose design-forward App Store screenshots from assets/iOS captures.

Output: assets/store/ios/*.png at 1290x2796 (6.7-inch).
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "iOS"
OUT = ROOT / "assets" / "store" / "ios"
OUT.mkdir(parents=True, exist_ok=True)

# App Store 6.1" / 6.3" portrait (accepted: 1179x2556 or 1206x2622)
W, H = 1206, 2622

PAPER = (247, 250, 252)
TEAL = (15, 118, 110)
TEAL_SOFT = (204, 251, 241)
LINE_BRIGHT = (45, 212, 191)
SLATE = (74, 91, 102)

FONT_BOLD = "/System/Library/Fonts/ヒラギノ角ゴシック W8.ttc"
FONT_MED = "/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc"
FONT_REG = "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"

# (outfile, source, title, subtitle, mood)
SHOTS = [
    (
        "01_map",
        "IMG_0686.PNG",
        "つながりが見える配線マップ",
        "出力・ケーブル・入力をひと目で整理",
        "deep",
    ),
    (
        "02_disconnect",
        "IMG_0693.PNG",
        "線を選んで、タップで切断",
        "複雑な配線でも迷わず操作",
        "mist",
    ),
    (
        "03_add_cable",
        "IMG_0684.PNG",
        "規格・長さ・線色まで登録",
        "余りケーブルとしてすぐ使える",
        "mint",
    ),
    (
        "04_add_device",
        "IMG_0685.PNG",
        "デバイスも役割つきで整理",
        "PC・モニター・ゲーム機など",
        "deep",
    ),
    (
        "05_search",
        "IMG_0688.PNG",
        "使用中も余りもまとめて検索",
        "名前・規格・接続先で絞り込み",
        "mist",
    ),
    (
        "06_spare",
        "IMG_0689.PNG",
        "余ったケーブルをすぐ把握",
        "未接続だけを一覧でチェック",
        "mint",
    ),
    (
        "07_pick_line",
        "IMG_0691.PNG",
        "交錯した線も選べる",
        "どの接続かすぐ特定",
        "deep",
    ),
    (
        "08_sync",
        "IMG_0690.PNG",
        "ログインでクラウド自動同期",
        "Apple・Google・メール対応",
        "mist",
    ),
]

# Caption on top for most; bottom for sheet-heavy screens so UI stays large
CAPTION_TOP = [True, True, False, False, True, True, True, False]


def font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(path, size=size, index=0)


def mood_colors(mood: str):
    if mood == "mist":
        return (236, 244, 246), (210, 232, 228), TEAL
    if mood == "mint":
        return (220, 245, 240), (180, 228, 220), (12, 96, 90)
    return (12, 92, 86), (8, 58, 56), PAPER


def draw_atmosphere(canvas: Image.Image, base, accent, mood: str) -> None:
    layer = Image.new("RGBA", (W, H), (*base, 255))
    draw = ImageDraw.Draw(layer, "RGBA")

    orbs = [
        (-180, -120, 720, 720, (*LINE_BRIGHT, 55 if mood != "deep" else 35)),
        (W - 520, 180, 900, 900, (*TEAL_SOFT, 90 if mood != "deep" else 40)),
        (-100, H - 780, 980, 980, (*accent, 70 if mood != "deep" else 45)),
        (W - 640, H - 520, 760, 760, (*LINE_BRIGHT, 40)),
    ]
    for x0, y0, ww, hh, fill in orbs:
        draw.ellipse((x0, y0, x0 + ww, y0 + hh), fill=fill)

    arc_color = (*TEAL, 38) if mood != "deep" else (*LINE_BRIGHT, 48)
    for i, offset in enumerate((0, 140, 280)):
        bbox = (-200 + offset, 900 + i * 40, W + 120, H - 40 + i * 20)
        draw.arc(bbox, start=200, end=340, fill=arc_color, width=10)

    blurred = layer.filter(ImageFilter.GaussianBlur(radius=48))
    canvas.paste(blurred.convert("RGB"))


def rounded_mask(size: tuple[int, int], radius: int) -> Image.Image:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size[0], size[1]), radius=radius, fill=255
    )
    return mask


def fit_phone(src: Image.Image, max_w: int, max_h: int) -> Image.Image:
    img = src.convert("RGBA")
    scale = min(max_w / img.width, max_h / img.height)
    return img.resize(
        (max(1, int(img.width * scale)), max(1, int(img.height * scale))),
        Image.Resampling.LANCZOS,
    )


def phone_with_frame(src: Image.Image) -> Image.Image:
    pad = 16
    radius = 72
    frame_w = src.width + pad * 2
    frame_h = src.height + pad * 2
    frame = Image.new("RGBA", (frame_w, frame_h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(frame)
    draw.rounded_rectangle(
        (0, 0, frame_w - 1, frame_h - 1),
        radius=radius,
        fill=(18, 28, 34, 255),
    )
    draw.rounded_rectangle(
        (3, 3, frame_w - 4, frame_h - 4),
        radius=radius - 3,
        fill=(245, 248, 250, 255),
    )
    screen_mask = rounded_mask(src.size, radius - 12)
    screen = Image.new("RGBA", src.size, (0, 0, 0, 0))
    screen.paste(src, (0, 0), screen_mask)
    frame.paste(screen, (pad, pad), screen)
    return frame


def drop_shadow(size: tuple[int, int], radius: int = 52) -> Image.Image:
    shadow = Image.new("RGBA", (size[0] + 120, size[1] + 120), (0, 0, 0, 0))
    draw = ImageDraw.Draw(shadow)
    inset = 40
    draw.rounded_rectangle(
        (inset, inset + 16, inset + size[0], inset + size[1]),
        radius=radius,
        fill=(8, 30, 34, 88),
    )
    return shadow.filter(ImageFilter.GaussianBlur(radius=26))


def draw_caption(canvas: Image.Image, title: str, subtitle: str, text_main, text_sub, top: bool) -> int:
    draw = ImageDraw.Draw(canvas)
    title_f = font(FONT_BOLD, 62)
    sub_f = font(FONT_MED, 33)
    brand_f = font(FONT_REG, 26)

    if top:
        y0 = 100
        brand_fill = TEAL_SOFT if text_main == PAPER else TEAL
        draw.text((72, y0), "PlugMap", font=brand_f, fill=brand_fill)
        draw.text((72, y0 + 46), title, font=title_f, fill=text_main)
        draw.text((72, y0 + 136), subtitle, font=sub_f, fill=text_sub)
        underline = TEAL_SOFT if text_main == PAPER else LINE_BRIGHT
        draw.rounded_rectangle((72, y0 + 196, 210, y0 + 206), radius=4, fill=underline)
        return y0 + 236

    y0 = H - 248
    draw.text((72, y0), title, font=title_f, fill=text_main)
    draw.text((72, y0 + 88), subtitle, font=sub_f, fill=text_sub)
    return y0 - 28


def compose(outfile: str, source: str, title: str, subtitle: str, mood: str, caption_top: bool) -> Path:
    base, accent, text_main = mood_colors(mood)
    text_sub = TEAL_SOFT if text_main == PAPER else SLATE

    canvas = Image.new("RGB", (W, H), base)
    draw_atmosphere(canvas, base, accent, mood)
    caption_edge = draw_caption(canvas, title, subtitle, text_main, text_sub, top=caption_top)

    src = Image.open(SRC / source)
    if caption_top:
        max_h = H - caption_edge - 48
        max_w = W - 72
        y_mode = "bottom"
    else:
        max_h = caption_edge - 72
        max_w = W - 72
        y_mode = "top"

    phone = phone_with_frame(fit_phone(src, max_w, max_h))
    shadow = drop_shadow(phone.size)
    x = (W - phone.width) // 2
    y = H - phone.height - 42 if y_mode == "bottom" else 78

    rgba = canvas.convert("RGBA")
    rgba.alpha_composite(shadow, (x - 40, y - 40))
    rgba.alpha_composite(phone, (x, y))

    out = OUT / f"{outfile}.png"
    rgba.convert("RGB").save(out, optimize=True)
    print(f"saved {out.name} ({out.stat().st_size:,} bytes)")
    return out


def main() -> None:
    # Clear previous outputs so numbering stays clean
    for old in OUT.glob("*.png"):
        old.unlink()

    for shot, top in zip(SHOTS, CAPTION_TOP):
        compose(*shot, caption_top=top)


if __name__ == "__main__":
    main()
