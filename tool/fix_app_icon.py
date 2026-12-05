from PIL import Image, ImageDraw, ImageFilter

src = r"C:\Users\k-wada\.cursor\projects\e-PlugMap\assets\plugmap_icon_v2.jpg"
out_full = r"e:\PlugMap\assets\brand\app_icon.png"
out_fg = r"e:\PlugMap\assets\brand\app_icon_foreground.png"

bg_rgb = (45, 212, 191)  # #2DD4BF
ink = (15, 118, 110, 255)  # #0F766E
dot = (13, 148, 136, 80)
bg = (*bg_rgb, 255)

src_im = Image.open(src).convert("RGBA").resize((1024, 1024), Image.Resampling.LANCZOS)
px = src_im.load()

mask = Image.new("L", (1024, 1024), 0)
mp = mask.load()
for y in range(1024):
    for x in range(1024):
        r, g, b, a = px[x, y]
        brightness = (r + g + b) / 3
        if a > 200 and brightness < 120 and g >= r - 15:
            mp[x, y] = 255

mask = mask.filter(ImageFilter.MedianFilter(size=3))
mask = mask.filter(ImageFilter.SMOOTH_MORE)

mark = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
mark_px = mark.load()
for y in range(1024):
    for x in range(1024):
        if mp[x, y] > 40:
            mark_px[x, y] = (*ink[:3], mp[x, y])

# Crop to the actual graphic so scaling isn't diluted by empty padding.
bbox = mark.getbbox()
if bbox is None:
    raise SystemExit("mark not found in source")
cropped = mark.crop(bbox)


def fit_mark(target: int) -> Image.Image:
    """Scale cropped mark to fit inside a square of `target` px."""
    w, h = cropped.size
    scale = min(target / w, target / h)
    nw, nh = max(1, int(w * scale)), max(1, int(h * scale))
    return cropped.resize((nw, nh), Image.Resampling.LANCZOS)


def compose(mark_fit: int, dot_step: int, margin: int) -> Image.Image:
    canvas = Image.new("RGBA", (1024, 1024), bg)
    draw = ImageDraw.Draw(canvas)
    for y in range(margin, 1024 - margin, dot_step):
        for x in range(margin, 1024 - margin, dot_step):
            draw.ellipse((x - 2, y - 2, x + 2, y + 2), fill=dot)

    scaled = fit_mark(mark_fit)
    ox = (1024 - scaled.size[0]) // 2
    oy = (1024 - scaled.size[1]) // 2
    canvas.paste(scaled, (ox, oy), scaled)

    canvas_px = canvas.load()
    for i in range(1024):
        for x, y in (
            (i, 0),
            (i, 1),
            (i, 1022),
            (i, 1023),
            (0, i),
            (1, i),
            (1022, i),
            (1023, i),
        ):
            canvas_px[x, y] = bg
    return canvas


# Full icon: mark fills most of the square.
full = compose(mark_fit=920, dot_step=34, margin=40)
# Adaptive foreground: still large, slight inset for circular masks.
fg = compose(mark_fit=820, dot_step=36, margin=56)
full.save(out_full)
fg.save(out_fg)
print("bbox", bbox)
print("wrote", out_full)
print("wrote", out_fg)
