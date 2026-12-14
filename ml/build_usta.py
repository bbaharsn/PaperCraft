"""Usta (3. ajan) için ekran başına doğru cevap yazar: PaperCraft'ın açabileceği sayfa JSON'u.

Kullanım:
    python build_usta.py <veri_seti_klasörü> <mimar_klasörü> <çıktı_klasörü>

Girdi Mimar'ın düzenlediği listedir; renkler ekran görüntüsünün piksellerinden okunur
(uygulamadaki ElementColorizer ile aynı kurallar). Çıktıda öğe kimliği (id) yok, onu
uygulama verir. Ölçülemeyen özellikler (ikon adı, sekme listesi) yazılmaz; uygulama
katalogdaki varsayılanı kullanır.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

SCREEN_HEIGHT_PT = 852
SCREEN_WIDTH_PT = 393
PLAIN_BUTTON_DISTANCE = 30   # buton rengi sayfanınkine bu kadar yakınsa yalın buton
TEXT_STYLES = (("largeTitle", 34), ("title", 28), ("body", 17), ("caption", 12))  # büyükten küçüğe


def hex_color(rgb):
    return "#{:02X}{:02X}{:02X}".format(*rgb)


def distance(a, b):
    return math.dist(a, b)


class Pixels:
    """Görselin küçük kopyası; bölgelerin renklerini ölçer (uygulamadaki ImagePixels'in eşi)."""

    def __init__(self, image, max_side=512):
        scale = min(1, max_side / max(image.size))
        size = (max(1, round(image.width * scale)), max(1, round(image.height * scale)))
        self.rgb = np.asarray(image.convert("RGB").resize(size, Image.NEAREST), dtype=np.int64)

    def colors(self, box):
        """Bölgedeki renkler, en sıktan aza: [(rgb, pay)]. Yakın renkler 16'lık basamaklarda toplanır."""
        h, w, _ = self.rgb.shape
        x0 = min(w - 1, int(box[0] / 1000 * w))
        y0 = min(h - 1, int(box[1] / 1000 * h))
        x1 = min(w, max(x0 + 1, math.ceil(box[2] / 1000 * w)))
        y1 = min(h, max(y0 + 1, math.ceil(box[3] / 1000 * h)))
        return self._group(self.rgb[y0:y1, x0:x1].reshape(-1, 3))

    def dominant(self, box):
        return self.colors(box)[0][0]

    def contrasting(self, box, against, minimum=60):
        """Zeminden en farklı, en az %3 yer kaplayan renk: yazının rengi. Yoksa None."""
        best, best_distance = None, minimum
        for rgb, share in self.colors(box):
            if share >= 0.03 and distance(rgb, against) >= best_distance:
                best, best_distance = rgb, distance(rgb, against)
        return best

    def edge_color(self, strip=0.03):
        """Sol, sağ ve alt kenar şeridinin en sık rengi: sayfanın arka planı."""
        h, w, _ = self.rgb.shape
        side, bottom = min(w // 2, max(1, int(w * strip))), min(h, max(1, int(h * strip)))
        parts = [self.rgb[:, :side], self.rgb[:, w - side:], self.rgb[h - bottom:, side:w - side]]
        return self._group(np.concatenate([p.reshape(-1, 3) for p in parts]))[0][0]

    @staticmethod
    def _group(pixels):
        keys = (pixels[:, 0] >> 4) << 8 | (pixels[:, 1] >> 4) << 4 | (pixels[:, 2] >> 4)
        unique, inverse, counts = np.unique(keys, return_inverse=True, return_counts=True)
        sums = np.zeros((len(unique), 3), dtype=np.int64)
        np.add.at(sums, inverse, pixels)
        order = np.argsort(-counts, kind="stable")
        return [(tuple(int(v) for v in sums[i] // counts[i]), counts[i] / len(pixels)) for i in order]


def text_style(text, width_pt, height_pt):
    """Yazının kutusuna sığan en büyük stil. Satır sayısı harf sayısından tahmin edilir
    (ortalama harf genişliği, boyun yarısı)."""
    for name, size in TEXT_STYLES:
        lines = max(1, math.ceil(len(text) * 0.5 * size / max(width_pt, 1)))
        if lines * size * 1.2 <= height_pt * 1.05:
            return name
    return "caption"


def properties(item, pixels, page):
    box, kind, text = item["bbox_2d"], item["label"], item.get("text")
    props = {}
    dominant = pixels.dominant(box)
    if kind == "text":
        props["text"] = text or ""
        width_pt = (box[2] - box[0]) / 1000 * SCREEN_WIDTH_PT
        height_pt = (box[3] - box[1]) / 1000 * SCREEN_HEIGHT_PT
        props["textStyle"] = text_style(props["text"], width_pt, height_pt)
        centered = abs(box[0] + box[2] - 1000) < 60 and box[0] > 60
        props["textAlignment"] = "center" if centered else "leading"
        ink = pixels.contrasting(box, dominant)
        if ink:
            props["contentColor"] = hex_color(ink)
    elif kind == "button":
        if text:
            props["text"] = text
        ink = pixels.contrasting(box, dominant)
        if distance(dominant, page) < PLAIN_BUTTON_DISTANCE:   # zemini yok: yalın buton
            props["fill"] = "plain"
            if ink:
                props["fillColor"] = hex_color(ink)
        else:
            props["fill"] = "filled"
            props["fillColor"] = hex_color(dominant)
            if ink:
                props["contentColor"] = hex_color(ink)
    elif kind == "textField":
        if text:
            props["placeholder"] = text
    elif kind == "symbol":
        ink = pixels.contrasting(box, dominant)
        props["tintColor"] = hex_color(ink or dominant)
    elif kind in ("box", "navigationBar", "tabBar"):
        props["fillColor"] = hex_color(dominant)
        if kind == "navigationBar" and text:
            props["text"] = text
    return props


def usta_page(items, pixels):
    page = pixels.edge_color()
    elements = []
    for item in items:
        if item["label"] == "unknown":
            continue  # PaperCraft'ta karşılığı yok
        l, t, r, b = (v / 1000 for v in item["bbox_2d"])
        elements.append({
            "type": item["label"],
            "frame": {"x": round(l, 3), "y": round(t, 3), "width": round(r - l, 3), "height": round(b - t, 3)},
            "properties": properties(item, pixels, page),
        })
    return {"background": hex_color(page), "elements": elements}


def main(source, mimar, out):
    source, mimar, out = Path(source), Path(mimar), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    files = sorted(mimar.glob("[0-9][0-9][0-9][0-9].json"))
    for path in files:
        items = json.loads(path.read_text())["output"]
        with Image.open(source / "images" / f"{path.stem}.png") as image:
            pixels = Pixels(image)
        (out / path.name).write_text(json.dumps(usta_page(items, pixels), ensure_ascii=False))
    print(f"{len(files)} Usta cevabı -> {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3])
