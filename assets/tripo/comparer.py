import sys, site, os
sys.path.append(site.getusersitepackages())
from PIL import Image
s, n = sys.argv[1:3]
a = Image.open(os.path.join(s, "dl", n + ".webp")).convert("RGB"); a.thumbnail((420, 420))
b = Image.open(os.path.join(s, n + "_v.png"))
o = Image.new("RGB", (b.width + 420, 420), (0, 0, 0)); o.paste(a, (0, 0)); o.paste(b, (420, 0)); o.save(os.path.join(s, n + "_cmp.png"))
