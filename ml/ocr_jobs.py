"""Yazısı girilmemiş yazı/buton/metin kutusu öğelerini listeler (Vision'a okutmak için).

Kullanım:
    python ocr_jobs.py <veri_seti_klasörü> <çıktı.json>

Çıktı: [{"screen": "0001", "id": "7", "image": "<yol>", "bbox": [x, y, w, h]}] (piksel).
"""
import json
import sys
from pathlib import Path

from convert_muianno import SCREEN_GLOB, map_type

READ_TYPES = ("text", "button", "textField")


def missing_text(raw):
    return [el for el in raw["annotations"]["elements"]
            if map_type(el["type"]) in READ_TYPES and not el.get("text")
            and el["bbox"]["w"] > 0 and el["bbox"]["h"] > 0]


def main(source, out):
    source = Path(source)
    jobs = []
    for path in sorted((source / "annotations").glob(SCREEN_GLOB)):
        for el in missing_text(json.loads(path.read_text())):
            b = el["bbox"]
            jobs.append({"screen": path.stem, "id": str(el["id"]),
                         "image": str(source / "images" / f"{path.stem}.png"),
                         "bbox": [b["x"], b["y"], b["w"], b["h"]]})
    Path(out).write_text(json.dumps(jobs))
    print(f"{len(jobs)} boş yazı -> {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
