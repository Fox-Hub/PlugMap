"""Compose Play Store phone screenshots with caption banners.

Input: assets/store/raw/*.png
Output: assets/store/play/*.png at 1080x1920
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(r"e:\PlugMap\assets\store")
RAW = ROOT / "raw"
OUT = ROOT / "play"
OUT.mkdir(parents=True, exist_ok=True)

W, H = 1080, 1920
BANNER_H = 320
BG = (15, 118, 110)  # #0F766E
FG = (247, 250, 252)  # paper
ACCENT = (204, 251, 241)  # tealSoft

SHOTS = [
    ("01", "plugmap-home.png", "つながりをマップで見える化", "出力・ケーブル・入力をひと目で整理"),
    ("02", "plugmap-add-device.png", "デバイスをかんたん登録", "PC・モニター・ハブなどを追加"),
    ("03", "plugmap-add-cable.png", "ケーブルも規格・長さで管理", "余りケーブルとしてすぐ使える"),
    ("04", "plugmap-search.png", "使用中も余りもまとめて検索", "名前・規格・接続先で絞り込み"),
    ("05", "plugmap-login.png", "ログインでクラウド自動同期", "メール / Google / Apple 対応"),
    ("06", "plugmap-spare-ok.png", "余りケーブルを一覧で整理", "未接続のケーブルをすぐ把握"),
    ("07", "plugmap-detail.png", "詳細を開いて接続を確認", "編集・削除もここから"),
    ("08", "plugmap-add-menu.png", "追加も接続もスムーズに", "デバイスとケーブルをすぐ登録"),
]


def font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        r"C:\Windows\Fonts\YuGothB.ttc",
        r"C:\Windows\Fonts\msgothic.ttc",
        r"C:\Windows\Fonts\meiryo.ttc",
        r"C:\Windows\Fonts\arial.ttf",
    ]
    for path in candidates:
        if Path(path).exists():
            try:
                return ImageFont.truetype(path, size=size, index=0)
            except OSError:
                continue
    return ImageFont.load_default()


def fit_phone(src: Image.Image, max_w: int, max_h: int) -> Image.Image:
    img = src.convert("RGB")
    # Prefer center crop to phone aspect if very tall status areas exist
    scale = min(max_w / img.width, max_h / img.height)
    resized = img.resize(
        (max(1, int(img.width * scale)), max(1, int(img.height * scale))),
        Image.Resampling.LANCZOS,
    )
    return resized


def compose(index: str, filename: str, title: str, subtitle: str) -> Path:
    src_path = RAW / filename
    if not src_path.exists() or src_path.stat().st_size == 0:
        raise FileNotFoundError(src_path)

    canvas = Image.new("RGB", (W, H), BG)
    draw = ImageDraw.Draw(canvas)

    title_font = font(54)
    sub_font = font(34)

    # Caption block
    draw.rectangle((0, 0, W, BANNER_H), fill=BG)
    draw.text((64, 88), title, font=title_font, fill=FG)
    draw.text((64, 170), subtitle, font=sub_font, fill=ACCENT)

    phone = fit_phone(Image.open(src_path), W - 80, H - BANNER_H - 60)
    x = (W - phone.width) // 2
    y = BANNER_H + (H - BANNER_H - phone.height) // 2
    # Soft card behind phone
    card = Image.new("RGB", (phone.width + 24, phone.height + 24), (10, 90, 84))
    canvas.paste(card, (x - 12, y - 12))
    canvas.paste(phone, (x, y))

    out = OUT / f"{index}_{Path(filename).stem}.png"
    canvas.save(out, optimize=True)
    print(f"saved {out.name} ({out.stat().st_size} bytes)")
    return out


def main() -> None:
    # Prefer spare2 if spare is empty
    spare = RAW / "plugmap-spare.png"
    spare2 = RAW / "plugmap-spare2.png"
    if spare2.exists() and (not spare.exists() or spare.stat().st_size == 0):
        # keep using spare2 via SHOTS entry
        pass

    for item in SHOTS:
        compose(*item)


if __name__ == "__main__":
    main()
