from pathlib import Path

from PIL import Image

src_dir = Path(r"C:\Users\k-wada\.cursor\projects\e-PlugMap\assets")
out_dir = Path(r"e:\PlugMap\assets\brand")
out_dir.mkdir(parents=True, exist_ok=True)

targets = [
    ("plugmap_feature_graphic_v1.jpg", "feature_graphic_v1_1024x500.png"),
    ("plugmap_feature_graphic_v2.jpg", "feature_graphic_v2_1024x500.png"),
]

for src_name, out_name in targets:
    src = src_dir / src_name
    img = Image.open(src).convert("RGB")
    target_w, target_h = 1024, 500
    scale = max(target_w / img.width, target_h / img.height)
    resized = img.resize(
        (int(img.width * scale), int(img.height * scale)),
        Image.Resampling.LANCZOS,
    )
    left = (resized.width - target_w) // 2
    top = (resized.height - target_h) // 2
    cropped = resized.crop((left, top, left + target_w, top + target_h))
    out = out_dir / out_name
    cropped.save(out, optimize=True)
    print(f"saved {out} ({cropped.size[0]}x{cropped.size[1]})")
