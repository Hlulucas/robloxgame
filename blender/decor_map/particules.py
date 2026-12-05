import sys, os
from PIL import Image, ImageDraw, ImageFilter
out = sys.argv[1]
S = 512
def base(): return Image.new("RGBA", (S, S), (255, 250, 235, 0))
# popcorn: white puffs with a butter shade, thin outline
im = base(); d = ImageDraw.Draw(im)
puffs = [(256, 170, 92), (166, 230, 88), (346, 226, 90), (206, 330, 86), (312, 330, 88), (256, 256, 96)]
for x, y, r in puffs: d.ellipse([x - r - 12, y - r - 12, x + r + 12, y + r + 12], fill=(214, 160, 60, 255))
for x, y, r in puffs: d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 224, 140, 255))
for x, y, r in puffs: d.ellipse([x - r * 0.86 - 6, y - r * 0.86 - 10, x + r * 0.72, y + r * 0.66], fill=(255, 250, 232, 255))
d.ellipse([226, 262, 296, 318], fill=(246, 190, 70, 255))
im.resize((128, 128), Image.LANCZOS).save(os.path.join(out, "popcorn.png"))
# petal: white so it can be tinted
im = Image.new("RGBA", (S, S), (255, 255, 255, 0)); d = ImageDraw.Draw(im)
d.polygon([(256, 40), (380, 170), (410, 300), (340, 430), (272, 400), (256, 460), (240, 400), (172, 430), (102, 300), (132, 170)], fill=(255, 255, 255, 255))
im = im.filter(ImageFilter.GaussianBlur(14))
px = im.split(); a = px[3].point(lambda v: min(255, int(max(0, v - 90) * 2.2)))
im = Image.merge("RGBA", (px[0].point(lambda v: 255), px[1].point(lambda v: 255), px[2].point(lambda v: 255), a))
im.resize((128, 128), Image.LANCZOS).save(os.path.join(out, "petale.png"))
