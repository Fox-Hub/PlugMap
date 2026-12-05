from pathlib import Path
import shutil

from PIL import Image

src = Path(r"C:\Users\k-wada\.cursor\projects\e-PlugMap\assets\plugmap_icon_v1_devices_cable.jpg")
brand = Path(r"e:\PlugMap\assets\brand")
brand.mkdir(parents=True, exist_ok=True)

backup = brand / "backup_before_v1"
backup.mkdir(exist_ok=True)
for name in ["app_icon.png", "app_icon_foreground.png", "plugmap_icon_1024.jpg"]:
    p = brand / name
    if p.exists():
        shutil.copy2(p, backup / name)

img = Image.open(src).convert("RGBA")
side = max(img.size)
canvas = Image.new("RGBA", (side, side), (45, 212, 191, 255))  # #2DD4BF
ox = (side - img.width) // 2
oy = (side - img.height) // 2
canvas.paste(img, (ox, oy), img)
icon = canvas.resize((1024, 1024), Image.Resampling.LANCZOS)

icon_path = brand / "app_icon.png"
icon.save(icon_path, optimize=True)

play_path = brand / "play_icon_512.png"
icon.resize((512, 512), Image.Resampling.LANCZOS).save(play_path, optimize=True)

px = icon.load()
w, h = icon.size
samples = [px[8, 8][:3], px[w - 9, 8][:3], px[8, h - 9][:3], px[w - 9, h - 9][:3]]
br = sum(s[0] for s in samples) // 4
bg = sum(s[1] for s in samples) // 4
bb = sum(s[2] for s in samples) // 4


def near_bg(r: int, g: int, b: int, tol: int = 38) -> bool:
    return abs(r - br) <= tol and abs(g - bg) <= tol and abs(b - bb) <= tol


fg = icon.copy()
fp = fg.load()
minx, miny, maxx, maxy = w, h, 0, 0
for y in range(h):
    for x in range(w):
        r, g, b, _a = fp[x, y]
        if near_bg(r, g, b):
            fp[x, y] = (0, 0, 0, 0)
        else:
            minx = min(minx, x)
            miny = min(miny, y)
            maxx = max(maxx, x)
            maxy = max(maxy, y)

pad = 8
bbox = (
    max(0, minx - pad),
    max(0, miny - pad),
    min(w, maxx + 1 + pad),
    min(h, maxy + 1 + pad),
)
content = fg.crop(bbox)

safe = int(1024 * 0.66)
content.thumbnail((safe, safe), Image.Resampling.LANCZOS)
fg_canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
cx = (1024 - content.width) // 2
cy = (1024 - content.height) // 2
fg_canvas.paste(content, (cx, cy), content)
fg_path = brand / "app_icon_foreground.png"
fg_canvas.save(fg_path, optimize=True)

shutil.copy2(src, brand / "plugmap_icon_v1_source.jpg")

print("saved", icon_path)
print("saved", fg_path)
print("saved", play_path)
print("content bbox", bbox, "fg size", content.size)
print("bg sample", (br, bg, bb))
