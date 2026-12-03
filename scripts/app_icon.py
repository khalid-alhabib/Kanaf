"""
Render the iPhone app icon in its three appearances (iOS 18+): light, dark and tinted.
  light  - black كنف on white
  dark   - white كنف on a transparent background (iOS draws its own dark background)
  tinted - white كنف on transparent (iOS turns it into the colour the person picked)
Usage: python3 scripts/app_icon.py path/to/ArefRuqaa-Bold.ttf
"""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

WORD, BIG, OUT = "كنف", 2048, 1024
font_path = sys.argv[1]
folder = Path(__file__).resolve().parent.parent / "ios/Kanaf/Assets.xcassets/AppIcon.appiconset"


def render(ink, background):
    img = Image.new("RGBA", (BIG, BIG), background)
    draw = ImageDraw.Draw(img)
    size = 1200
    while True:   # the word fills about 62% of the width, safe inside the icon mask
        font = ImageFont.truetype(font_path, size, layout_engine=ImageFont.Layout.RAQM)
        l, t, r, b = draw.textbbox((0, 0), WORD, font=font, direction="rtl", language="ar")
        if (r - l) <= BIG * 0.62 and (b - t) <= BIG * 0.62:
            break
        size -= 20
    draw.text(((BIG - (r - l)) / 2 - l, (BIG - (b - t)) / 2 - t), WORD, font=font, fill=ink,
              direction="rtl", language="ar")
    return img.resize((OUT, OUT), Image.LANCZOS)


render("black", "white").convert("RGB").save(folder / "icon-1024.png", optimize=True)   # no alpha for light
render("white", (0, 0, 0, 0)).save(folder / "icon-dark-1024.png", optimize=True)
render("white", (0, 0, 0, 0)).save(folder / "icon-tinted-1024.png", optimize=True)

image = {"idiom": "universal", "platform": "ios", "size": "1024x1024"}
contents = {
    "images": [
        {**image, "filename": "icon-1024.png"},
        {**image, "filename": "icon-dark-1024.png",
         "appearances": [{"appearance": "luminosity", "value": "dark"}]},
        {**image, "filename": "icon-tinted-1024.png",
         "appearances": [{"appearance": "luminosity", "value": "tinted"}]},
    ],
    "info": {"author": "xcode", "version": 1},
}
(folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
print("icons written to", folder)
