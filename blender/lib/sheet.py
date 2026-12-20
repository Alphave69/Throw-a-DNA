# Contact sheet: renders side by side, optionally with a concept crop above. Usage:
#   python sheet.py out.png render1.png render2.png ... [--concept concept.webp x0 y0 x1 y1]
import sys
from PIL import Image

args = sys.argv[1:]
concept = None
if "--concept" in args:
    i = args.index("--concept")
    concept = (args[i + 1], tuple(int(v) for v in args[i + 2:i + 6]))
    args = args[:i]
out, files = args[0], args[1:]
ims = [Image.open(f).convert("RGB") for f in files]
h = 420
ims = [im.resize((int(im.width * h / im.height), h)) for im in ims]
w = sum(im.width for im in ims)
top = None
if concept:
    top = Image.open(concept[0]).convert("RGB").crop(concept[1])
    top = top.resize((w, int(top.height * w / top.width)))
sheet = Image.new("RGB", (w, h + (top.height if top else 0)), (200, 200, 200))
y = 0
if top:
    sheet.paste(top, (0, 0))
    y = top.height
x = 0
for im in ims:
    sheet.paste(im, (x, y))
    x += im.width
sheet.save(out)
