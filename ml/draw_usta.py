"""Usta cevabını kaba bir PaperCraft sayfası olarak çizer, orijinalin yanına koyar.

Kullanım:
    python draw_usta.py <veri_seti_klasörü> <usta_klasörü> <çıktı_klasörü> [adet]

Solda ekran görüntüsü, sağda Usta JSON'undan çizilen sayfa. Gözle "aynı ekrana
benziyor mu" kontrolü için; uygulamanın gerçek çizimi değildir. Adet verilmezse
seed 42 ile 30 ekran seçilir.
"""
import json
import random
import sys
import textwrap
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

W, H = 393, 852
SIZES = {"largeTitle": 34, "title": 28, "headline": 17, "body": 17, "caption": 12}


def font(size):
    return ImageFont.load_default(size=size)


def write(pen, box, text, color, size, align="center"):
    """Yazıyı kutunun içine, sığdığı kadar satıra bölerek yazar."""
    f = font(size)
    per_line = max(1, int((box[2] - box[0]) / (size * 0.5)))
    lines = textwrap.wrap(text, per_line)[: max(1, int((box[3] - box[1]) // (size * 1.2)))]
    y = (box[1] + box[3]) / 2 - len(lines) * size * 0.6
    for line in lines:
        width = pen.textlength(line, font=f)
        x = box[0] if align == "leading" else (box[0] + box[2] - width) / 2
        pen.text((x, y), line, fill=color, font=f)
        y += size * 1.2


def render(page):
    img = Image.new("RGB", (W, H), page["background"])
    pen = ImageDraw.Draw(img)
    # büyükler önce çizilir ki üstlerindeki yazılar görünsün
    for el in sorted(page["elements"], key=lambda e: -e["frame"]["width"] * e["frame"]["height"]):
        f, p, kind = el["frame"], el["properties"], el["type"]
        box = [f["x"] * W, f["y"] * H, (f["x"] + f["width"]) * W, (f["y"] + f["height"]) * H]
        if kind in ("box", "navigationBar", "tabBar"):
            pen.rounded_rectangle(box, radius=8 if kind == "box" else 0, fill=p["fillColor"])
            if p.get("text"):
                write(pen, box, p["text"], "#111111", 17)
        elif kind == "button":
            if p["fill"] == "filled":
                pen.rounded_rectangle(box, radius=10, fill=p["fillColor"])
                color = p.get("contentColor", "#FFFFFF")
            else:
                color = p.get("fillColor", "#007AFF")
            write(pen, box, p.get("text", ""), color, 15)
        elif kind == "text":
            write(pen, box, p["text"], p.get("contentColor", "#111111"),
                  SIZES[p["textStyle"]], p["textAlignment"])
        elif kind == "textField":
            pen.rounded_rectangle(box, radius=8, outline="#C7C7CC", width=1)
            write(pen, [box[0] + 8, box[1], box[2], box[3]], p.get("placeholder", ""), "#8E8E93", 15, "leading")
        elif kind == "image":
            pen.rectangle(box, fill="#D1D1D6")
            pen.line(box, fill="#AEAEB2")
            pen.line([box[0], box[3], box[2], box[1]], fill="#AEAEB2")
        elif kind == "symbol":
            pen.ellipse(box, outline=p["tintColor"], width=2)
        elif kind == "switch":
            pen.rounded_rectangle(box, radius=(box[3] - box[1]) / 2, fill="#34C759")
        elif kind == "slider":
            mid = (box[1] + box[3]) / 2
            pen.line([box[0], mid, box[2], mid], fill="#007AFF", width=4)
    return img


def main(source, usta, out, count=30):
    source, usta, out = Path(source), Path(usta), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    files = sorted(usta.glob("[0-9][0-9][0-9][0-9].json"))
    for path in random.Random(42).sample(files, min(count, len(files))):
        with Image.open(source / "images" / f"{path.stem}.png") as original:
            left = original.convert("RGB").resize((W, H))
        sheet = Image.new("RGB", (W * 2 + 10, H), "#444444")
        sheet.paste(left, (0, 0))
        sheet.paste(render(json.loads(path.read_text())), (W + 10, 0))
        sheet.save(out / f"{path.stem}.png")
    print(f"{min(count, len(files))} karşılaştırma -> {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3], *(int(a) for a in sys.argv[4:5]))
