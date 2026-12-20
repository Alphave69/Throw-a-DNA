# Frames from anim_preview.py -> one looping GIF per action, plus a strip of 6 frames per action.
#   python gif.py <frames_dir> <out_dir> <prefix> [fps]
import os
import sys

from PIL import Image

src, out, prefix = sys.argv[1:4]
fps = int(sys.argv[4]) if len(sys.argv) > 4 else 12
os.makedirs(out, exist_ok=True)
rows = []
for name in sorted(os.listdir(src)):
    d = os.path.join(src, name)
    files = sorted(f for f in os.listdir(d) if f.endswith(".png"))
    ims = [Image.open(os.path.join(d, f)).convert("RGB") for f in files]
    pal = [im.convert("P", palette=Image.ADAPTIVE, colors=128) for im in ims]
    pal[0].save(os.path.join(out, f"{prefix}_{name}.gif"), save_all=True, append_images=pal[1:],
                duration=int(1000 / fps), loop=0, disposal=2)
    pick = [ims[round(i * (len(ims) - 1) / 5)] for i in range(6)]
    rows.append((name, pick))
w, h = rows[0][1][0].size
sheet = Image.new("RGB", (w * 6, h * len(rows)), (200, 200, 200))
for r, (name, pick) in enumerate(rows):
    for c, im in enumerate(pick):
        sheet.paste(im, (c * w, r * h))
sheet.save(os.path.join(out, f"{prefix}_animations.png"))
print("gifs:", [n for n, _ in rows])
