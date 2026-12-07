"""MUIAnno iOS-1K etiketlerini PaperCraft türlerine çevirir.

Kullanım:
    python convert_muianno.py <veri_seti_klasörü> <çıktı_klasörü>

Her ekran için <çıktı>/labels/<id>.json yazar. Kaynak klasöre dokunmaz.
Kaynakta yazısı girilmemiş öğelerin yazısı muianno_ocr.json'dan gelir (Apple Vision
ile okundu, bkz. ocr_missing.swift). Elle bulunan etiket hataları muianno_fixes.json'dan uygulanır; "skip": true olan
ekranlar (etiketi görselle hiç eşleşmeyenler) atlanır.
"""
import json
import sys
from pathlib import Path

# Kaynak tür (küçük harf) -> PaperCraft türü. None = atılır.
TYPE_MAP = {
    "label": "text", "plain text": "text", "text": "text", "clickable text": "text",
    "button": "button", "floating action button": "button",
    "text field": "textField", "search bar": "textField",
    "image": "image", "logo": "image", "illustration": "image",
    "avatar": "image", "map view": "image", "gallery": "image",
    "icon": "symbol",
    "card": "box", "rect": "box", "banner": "box", "dialog": "box", "bottom sheet": "box",
    "switch": "switch", "toggle": "switch",
    "slider": "slider",
    "top navigation bar": "navigationBar", "toolbar": "navigationBar",
    "tab bar": "tabBar",
    "tab": None,  # sekme barının parçası
}


def map_type(source_type):
    return TYPE_MAP.get(source_type.strip().lower(), "unknown")


def clamp(value):
    return min(max(value, 0.0), 1.0)


def area(b):
    return max(b[2] - b[0], 0) * max(b[3] - b[1], 0)


def overlap(outer, inner):
    """inner kutusunun ne kadarı outer'ın içinde (0-1)."""
    cut = [max(outer[0], inner[0]), max(outer[1], inner[1]),
           min(outer[2], inner[2]), min(outer[3], inner[3])]
    return area(cut) / area(inner)


BARS = ("tabBar", "navigationBar")
SCREEN_GLOB = "[0-9][0-9][0-9][0-9].json"  # iCloud "0001 2.json" kopyaları alınmaz


def merge_into_containers(elements):
    """Buton, metin kutusu, sekme barı ve üst barın içindeki parçaları onlara katar.

    PaperCraft'ta bunlar yazısı ve ikonuyla tek öğe. İçteki yazılar, kabın
    kendi yazısı boşsa onun yazısı olur. Butonun içindeki yarısından büyük
    görseller (kart resmi gibi) kalır; barlar içindeki her şeyi alır.
    """
    dropped = set()
    for button in sorted(elements, key=lambda e: e["type"] not in BARS):  # önce barlar
        if button["type"] not in ("button", "textField") + BARS or button["id"] in dropped:
            continue
        inside = [e for e in elements
                  if e is not button and e["id"] not in dropped
                  and overlap(button["bbox"], e["bbox"]) >= 0.9]
        parts = [e for e in inside
                 if button["type"] in BARS or e["type"] in ("text", "symbol")
                 or (button["type"] == "button" and e["type"] == "unknown")
                 or (button["type"] == "textField" and e["type"] == "textField")
                 or (button["type"] == "button" and e["type"] == "image"
                     and area(e["bbox"]) < 0.5 * area(button["bbox"]))]
        if not button["text"]:
            texts = sorted((e for e in parts if e["type"] == "text" and e["text"]),
                           key=lambda e: (e["bbox"][1], e["bbox"][0]))
            button["text"] = " ".join(e["text"] for e in texts) or None
        dropped.update(e["id"] for e in parts)
    return [e for e in elements if e["id"] not in dropped]


def apply_fixes(elements, fixes):
    """Elle düzeltmeler: retype {id: tür}, delete [id], group [{type, ids}].

    group parçaları tek öğede toplar; kutusu parçaların kapladığı alan.
    Barlar (üst bar, sekme barı) ekranın tam genişliğine yayılır.
    """
    by_id = {e["id"]: e for e in elements}
    missing = (set(fixes.get("retype", {})) | set(fixes.get("delete", []))
               | {i for g in fixes.get("group", []) for i in g["ids"]}) - set(by_id)
    if missing:
        raise KeyError(f"düzeltmede olmayan id: {sorted(missing)}")
    for id, kind in fixes.get("retype", {}).items():
        by_id[id]["type"] = kind
    gone = set(fixes.get("delete", []))
    groups = []
    for n, group in enumerate(fixes.get("group", [])):
        boxes = [by_id[i]["bbox"] for i in group["ids"]]
        full = group["type"] in BARS
        groups.append({
            "id": f"g{n}", "type": group["type"],
            "bbox": [0.0 if full else min(b[0] for b in boxes), min(b[1] for b in boxes),
                     1.0 if full else max(b[2] for b in boxes), max(b[3] for b in boxes)],
            "text": None, "clickable": False,
        })
        gone.update(group["ids"])
    return [e for e in elements if e["id"] not in gone] + groups


def convert_screen(raw, screen_id, fixes=None, ocr=None):
    ocr = ocr or {}
    width = raw["image_info"]["width"]
    height = raw["image_info"]["height"]
    elements = []
    for el in raw["annotations"]["elements"]:
        kind = map_type(el["type"])
        if kind is None:
            continue
        b = el["bbox"]
        box = [
            clamp(b["x"] / width), clamp(b["y"] / height),
            clamp((b["x"] + b["w"]) / width), clamp((b["y"] + b["h"]) / height),
        ]
        if box[2] <= box[0] or box[3] <= box[1]:
            continue  # alanı olmayan kutu
        elements.append({
            "id": str(el["id"]),
            "type": kind,
            "bbox": [round(v, 4) for v in box],
            "text": el.get("text") or ocr.get(str(el["id"])) or None,
            "clickable": bool(el.get("isClickable", False)),
        })
    elements = merge_into_containers(elements)
    if fixes:
        elements = merge_into_containers(apply_fixes(elements, fixes))
    return {"screen_id": screen_id, "width": width, "height": height, "elements": elements}


def main(source, out):
    source, labels = Path(source), Path(out) / "labels"
    if labels.exists():
        for old in labels.glob("*.json"):
            old.unlink()  # atlanan ekranlardan eski dosya kalmasın
    labels.mkdir(parents=True, exist_ok=True)
    fixes_path = Path(__file__).with_name("muianno_fixes.json")
    all_fixes = json.loads(fixes_path.read_text()) if fixes_path.exists() else {}
    ocr_path = Path(__file__).with_name("muianno_ocr.json")
    all_ocr = json.loads(ocr_path.read_text()) if ocr_path.exists() else {}
    count = 0
    for path in sorted((source / "annotations").glob(SCREEN_GLOB)):
        if all_fixes.get(path.stem, {}).get("skip"):
            continue
        screen = convert_screen(json.loads(path.read_text()), path.stem, all_fixes.get(path.stem),
                                all_ocr.get(path.stem))
        (labels / path.name).write_text(json.dumps(screen, ensure_ascii=False, indent=1))
        count += 1
    print(f"{count} ekran yazıldı -> {labels}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
