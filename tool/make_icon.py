"""يعمل صور الأيقونة وشاشة البداية من رابط اللوجو (أي مقاس أو صيغة).

python tool/make_icon.py <logo_url_or_path>

بيطلّع في فولدر assets:
  icon.png             1024x1024  أيقونة التطبيق (خلفية بيضا)
  icon_fg.png          1024x1024  أيقونة أندرويد التكيفية (شفافة، مع هامش)
  splash.png           768x768    شاشة البداية
  splash_android12.png 1152x1152  شاشة البداية لأندرويد 12+
"""
import io
import os
import sys
import urllib.request

from PIL import Image, ImageChops

src = sys.argv[1]
os.makedirs("assets", exist_ok=True)

if src.startswith("http"):
    req = urllib.request.Request(src, headers={"User-Agent": "Mozilla/5.0"})
    data = urllib.request.urlopen(req, timeout=60).read()
else:
    data = open(src, "rb").read()

logo = Image.open(io.BytesIO(data)).convert("RGBA")

# شيل الحواف البيضا أو الشفافة حوالين اللوجو
white = Image.new("RGBA", logo.size, (255, 255, 255, 255))
flat = Image.alpha_composite(white, logo).convert("RGB")
diff = ImageChops.difference(flat, Image.new("RGB", flat.size, (255, 255, 255)))
bbox = diff.convert("L").point(lambda v: 255 if v > 18 else 0).getbbox()
if bbox:
    logo = logo.crop(bbox)


def place(canvas_size, box_ratio, background):
    canvas = Image.new("RGBA", (canvas_size, canvas_size), background)
    box = int(canvas_size * box_ratio)
    l = logo.copy()
    l.thumbnail((box, box), Image.LANCZOS)
    x = (canvas_size - l.width) // 2
    y = (canvas_size - l.height) // 2
    canvas.alpha_composite(l, (x, y))
    return canvas


place(1024, 0.78, (255, 255, 255, 255)).convert("RGB").save("assets/icon.png")
place(1024, 0.58, (0, 0, 0, 0)).save("assets/icon_fg.png")
place(768, 0.90, (0, 0, 0, 0)).save("assets/splash.png")
place(1152, 0.55, (0, 0, 0, 0)).save("assets/splash_android12.png")
print("Logo images written to assets/ (logo size after trim: %dx%d)" % logo.size)
