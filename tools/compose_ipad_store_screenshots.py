"""Compose landscape App Store screenshots for iPad from assets/store/ipad.

Output: assets/store/ipad_out/*.png at 2732x2048 (13-inch landscape, required).
Also writes 2360x1640 copies for the optional 11-inch slot.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "store" / "ipad"
OUT = ROOT / "assets" / "store" / "ipad_out"
OUT_11 = ROOT / "assets" / "store" / "ipad_out_11"
OUT.mkdir(parents=True, exist_ok=True)
OUT_11.mkdir(parents=True, exist_ok=True)

# 13" landscape (required)
W, H = 2732, 2048
# 11" landscape (optional; matches source capture size)
W11, H11 = 2360, 1640

PAPER = (247, 250, 252)
TEAL = (15, 118, 110)
TEAL_SOFT = (204, 251, 241)
LINE_BRIGHT = (45, 212, 191)
SLATE = (74, 91, 102)

FONT_BOLD = "/System/Library/Fonts/ヒラギノ角ゴシック W8.ttc"
FONT_MED = "/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc"
FONT_REG = "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"

SHOTS = [
    (
        "01_map",
        "IMG_0013.PNG",
        "つながりが見える配線マップ",
        "出力・ケーブル・入力をひと目で整理",
        "deep",
    ),
    (
        "02_disconnect",
        "IMG_0020.PNG",
        "線を選んで、タップで切断",
        "複雑な配線でも迷わず操作",
        "mist",
    ),
    (
        "03_add_cable",
        "IMG_0019.PNG",
        "規格・長さ・線色まで登録",
        "余りケーブルとしてすぐ使える",
        "mint",
    ),
    (
        "04_add_device",
        "IMG_0018.PNG",
        "デバイスも役割つきで整理",
        "PC・モニター・ゲーム機など",
        "deep",
    ),
    (
        "05_search",
        "IMG_0017.PNG",
        "使用中も余りもまとめて検索",
        "名前・規格・接続先で絞り込み",
        "mist",
    ),
    (
        "06_spare",
        "IMG_0016.PNG",
        "余ったケーブルをすぐ把握",
        "未接続だけを一覧でチェック",
        "mint",
    ),
    (
        "07_pick_line",
        "IMG_0015.PNG",
        "交錯した線も選べる",
        "どの接続かすぐ特定",
        "deep",
    ),
    (
        "08_sync",
        "IMG_0014.PNG",
        "ログインでクラウド自動同期",
        "Apple・Google・メール対応",
        "mist",
    ),
]


def font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(path, size=size, index=0)


def mood_colors(mood: str):
    if mood == "mist":
        return (236, 244, 246), (210, 232, 228), TEAL
    if mood == "mint":
        return (220, 245, 240), (180, 228, 220), (12, 96, 90)
    return (12, 92, 86), (8, 58, 56), PAPER


def draw_atmosphere(canvas: Image.Image, base, accent, mood: str) -> None:
    w, h = canvas.size
    layer = Image.new("RGBA", (w, h), (*base, 255))
    draw = ImageDraw.Draw(layer, "RGBA")
    orbs = [
        (-w * 0.12, -h * 0.25, w * 0.55, h * 0.8, (*LINE_BRIGHT, 50 if mood != "deep" else 32)),
        (w * 0.4, -h * 0.15, w * 0.7, h * 0.85, (*TEAL_SOFT, 85 if mood != "deep" else 38)),
        (-w * 0.08, h * 0.35, w * 0.6, h * 0.95, (*accent, 65 if mood != "deep" else 42)),
        (w * 0.55, h * 0.4, w * 0.6, h * 0.85, (*LINE_BRIGHT, 36)),
    ]
    for x0, y0, ww, hh, fill in orbs:
        draw.ellipse((x0, y0, x0 + ww, y0 + hh), fill=fill)

    arc = (*TEAL, 36) if mood != "deep" else (*LINE_BRIGHT, 44)
    for i, offset in enumerate((0, 120, 240)):
        draw.arc(
            (-200 + offset, int(h * 0.2) + i * 30, w + 160, h + 80 + i * 20),
            start=200,
            end=340,
            fill=arc,
            width=10,
        )

    canvas.paste(layer.filter(ImageFilter.GaussianBlur(radius=42)).convert("RGB"))


def rounded_mask(size: tuple[int, int], radius: int) -> Image.Image:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0], size[1]), radius=radius, fill=255)
    return mask


def fit(src: Image.Image, max_w: int, max_h: int) -> Image.Image:
    img = src.convert("RGBA")
    scale = min(max_w / img.width, max_h / img.height)
    return img.resize(
        (max(1, int(img.width * scale)), max(1, int(img.height * scale))),
        Image.Resampling.LANCZOS,
    )


def device_frame(src: Image.Image) -> Image.Image:
    pad = 14
    radius = 42
    fw, fh = src.width + pad * 2, src.height + pad * 2
    frame = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(frame)
    draw.rounded_rectangle((0, 0, fw - 1, fh - 1), radius=radius, fill=(18, 28, 34, 255))
    draw.rounded_rectangle((3, 3, fw - 4, fh - 4), radius=radius - 3, fill=(245, 248, 250, 255))
    screen = Image.new("RGBA", src.size, (0, 0, 0, 0))
    screen.paste(src, (0, 0), rounded_mask(src.size, radius - 10))
    frame.paste(screen, (pad, pad), screen)
    return frame


def drop_shadow(size: tuple[int, int]) -> Image.Image:
    sh = Image.new("RGBA", (size[0] + 120, size[1] + 120), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle(
        (40, 48, 40 + size[0], 48 + size[1]),
        radius=42,
        fill=(8, 30, 34, 90),
    )
    return sh.filter(ImageFilter.GaussianBlur(radius=28))


def wrap_title(title: str, max_chars: int = 11) -> list[str]:
    if len(title) <= max_chars:
        return [title]
    # Prefer break near middle for Japanese
    mid = len(title) // 2
    # break after 、 or ・ if present near mid
    for i in range(mid, len(title)):
        if title[i] in "、・ ":
            return [title[: i + 1].rstrip(), title[i + 1 :]]
    return [title[:mid], title[mid:]]


def compose(outfile: str, source: str, title: str, subtitle: str, mood: str, size: tuple[int, int], out_dir: Path) -> Path:
    w, h = size
    base, accent, text_main = mood_colors(mood)
    text_sub = TEAL_SOFT if text_main == PAPER else SLATE

    canvas = Image.new("RGB", (w, h), base)
    draw_atmosphere(canvas, base, accent, mood)

    # Left caption column
    scale = w / 2732
    brand_f = font(FONT_REG, max(22, int(30 * scale)))
    title_f = font(FONT_BOLD, max(42, int(64 * scale)))
    sub_f = font(FONT_MED, max(24, int(34 * scale)))

    draw = ImageDraw.Draw(canvas)
    brand_fill = TEAL_SOFT if text_main == PAPER else TEAL
    left_pad = int(88 * scale)
    top = int(h * 0.28)

    draw.text((left_pad, top - int(70 * scale)), "PlugMap", font=brand_f, fill=brand_fill)

    lines = wrap_title(title, max_chars=10 if scale < 0.95 else 11)
    ty = top
    for line in lines:
        draw.text((left_pad, ty), line, font=title_f, fill=text_main)
        ty += int(78 * scale)
    draw.text((left_pad, ty + int(18 * scale)), subtitle, font=sub_f, fill=text_sub)
    underline = TEAL_SOFT if text_main == PAPER else LINE_BRIGHT
    draw.rounded_rectangle(
        (left_pad, ty + int(90 * scale), left_pad + int(140 * scale), ty + int(100 * scale)),
        radius=4,
        fill=underline,
    )

    # Device on the right
    src = Image.open(SRC / source)
    caption_w = int(w * 0.34)
    max_w = w - caption_w - int(70 * scale)
    max_h = h - int(90 * scale)
    device = device_frame(fit(src, max_w, max_h))
    shadow = drop_shadow(device.size)

    dx = w - device.width - int(48 * scale)
    dy = (h - device.height) // 2

    rgba = canvas.convert("RGBA")
    rgba.alpha_composite(shadow, (dx - 40, dy - 40))
    rgba.alpha_composite(device, (dx, dy))

    out = out_dir / f"{outfile}.png"
    rgba.convert("RGB").save(out, optimize=True)
    print(f"saved {out.relative_to(ROOT)} ({w}x{h}, {out.stat().st_size:,} bytes)")
    return out


def main() -> None:
    for old in list(OUT.glob("*.png")) + list(OUT_11.glob("*.png")):
        old.unlink()

    for shot in SHOTS:
        compose(*shot, size=(W, H), out_dir=OUT)
        compose(*shot, size=(W11, H11), out_dir=OUT_11)


if __name__ == "__main__":
    main()
