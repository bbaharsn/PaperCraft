"""Etiket kutularını görselin üstüne çizer, gözle kontrol için.

Kullanım:
    python draw_check.py <veri_seti_klasörü> <labels_klasörü> <çıktı_klasörü> [adet]

Rastgele (seed 42) seçilen ekranları yarı boyutta PNG olarak yazar; adet
verilmezse hepsini. Her kutunun üstünde "<sıra><kısa tür>" yazar (12B = 12. öğe,
buton). Sıra, labels dosyasındaki elements listesinin sırasıdır.
"""
import json
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

COLORS = {
    "text": "#1f77b4", "button": "#d62728", "textField": "#2ca02c", "image": "#ff7f0e",
    "symbol": "#9467bd", "box": "#8c564b", "switch": "#e377c2", "slider": "#17becf",
    "navigationBar": "#bcbd22", "tabBar": "#7f7f7f", "unknown": "#000000",
}


CODES = {
    "text": "T", "button": "B", "textField": "F", "image": "I", "symbol": "S", "box": "X",
    "switch": "W", "slider": "L", "navigationBar": "N", "tabBar": "TB", "unknown": "U",
}
FONT = ImageFont.load_default(size=11)


def draw(image_path, screen, out_path):
    img = Image.open(image_path).convert("RGB")
    img = img.resize((img.width // 2, img.height // 2))  # bellek dostu, okumaya yeter
    pen = ImageDraw.Draw(img)
    for n, el in enumerate(screen["elements"]):
        x0, y0, x1, y1 = el["bbox"]
        box = [x0 * img.width, y0 * img.height, x1 * img.width, y1 * img.height]
        color = COLORS[el["type"]]
        pen.rectangle(box, outline=color, width=2)
        tag = f'{n}{CODES[el["type"]]}'
        pen.rectangle(pen.textbbox((box[0], box[1]), tag, font=FONT), fill="white")
        pen.text((box[0], box[1]), tag, fill=color, font=FONT)
    img.save(out_path)


def main(source, labels, out, count=None):
    source, labels, out = Path(source), Path(labels), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    files = sorted(labels.glob("[0-9][0-9][0-9][0-9].json"))
    chosen = random.Random(42).sample(files, count) if count else files
    for path in chosen:
        screen = json.loads(path.read_text())
        draw(source / "images" / f"{path.stem}.png", screen, out / f"{path.stem}.png")
    print(f"{len(chosen)} kontrol görseli -> {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3], *(int(a) for a in sys.argv[4:5]))
