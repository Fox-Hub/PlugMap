from PIL import Image

path = r"e:\PlugMap\android\app\src\main\res\mipmap-xxxhdpi\ic_launcher.png"
im = Image.open(path).convert("RGBA")
w, h = im.size
px = im.load()
print("size", w, h)
for name, xy in [
    ("tl", (0, 0)),
    ("tr", (w - 1, 0)),
    ("bl", (0, h - 1)),
    ("br", (w - 1, h - 1)),
    ("edge1", (1, 0)),
    ("mid", (w // 2, h // 2)),
]:
    print(name, px[xy])

bad = 0
for x in range(w):
    for y in (0, h - 1):
        r, g, b, a = px[x, y]
        if r > 250 and g > 250 and b > 250:
            bad += 1
for y in range(h):
    for x in (0, w - 1):
        r, g, b, a = px[x, y]
        if r > 250 and g > 250 and b > 250:
            bad += 1
print("nearwhite_border", bad)
