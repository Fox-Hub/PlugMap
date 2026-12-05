from pathlib import Path

from PIL import Image

play = Path(r"e:\PlugMap\assets\store\play")
for p in sorted(play.glob("*.png")):
    im = Image.open(p)
    print(f"{p.name}: {im.size} bytes={p.stat().st_size}")
