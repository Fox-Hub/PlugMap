from pathlib import Path

from PIL import Image, UnidentifiedImageError

raw = Path(r"e:\PlugMap\assets\store\raw")
for p in sorted(raw.glob("*.png")):
    if p.stat().st_size == 0:
        print(p.name, "EMPTY")
        continue
    try:
        im = Image.open(p)
        im.load()
        print(f"{p.name}: {im.size} mode={im.mode} bytes={p.stat().st_size}")
    except UnidentifiedImageError:
        print(p.name, "CORRUPT")
