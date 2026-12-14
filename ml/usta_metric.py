"""Usta'nın yazdığı sayfayı doğru sayfayla karşılaştırıp puan verir.

  elements: öğeler doğru yerde mi? Gözcü puanının aynısı (tür aynı, kutu IoU >= 0.5).
  properties: eşleşen öğelerin özelliklerinin ne kadarı doğru (yazı, stil, renk...).
              Renkler birbirine yakınsa (fark <= 30) doğru sayılır; gözle ayırt edilmez.
  background: sayfa rengi doğru mu (1 ya da 0).
"""
import json
import re

from gozcu_metric import match, score

COLOR = re.compile(r"^#[0-9A-Fa-f]{6}$")


def parse_page(text):
    """Modelin yazdığı metinden sayfayı çıkarır; okunamazsa None."""
    found = re.search(r"\{.*\}", text, re.S)
    try:
        page = json.loads(found.group(0)) if found else None
    except json.JSONDecodeError:
        return None
    if not isinstance(page, dict) or not isinstance(page.get("elements"), list):
        return None
    return page


def same(a, b):
    if isinstance(a, str) and isinstance(b, str) and COLOR.match(a) and COLOR.match(b):
        rgb = lambda c: [int(c[i:i + 2], 16) for i in (1, 3, 5)]  # noqa: E731
        return sum((x - y) ** 2 for x, y in zip(rgb(a), rgb(b))) ** 0.5 <= 30
    return a == b


def boxes(page):
    """Sayfa öğelerini Gözcü biçimine çevirir ki aynı eşleştirme kullanılsın."""
    out = []
    for e in page.get("elements", []):
        f = e.get("frame") if isinstance(e, dict) else None
        if not isinstance(f, dict) or not all(isinstance(f.get(k), (int, float)) for k in ("x", "y", "width", "height")):
            continue
        out.append({"label": e.get("type"), "properties": e.get("properties") or {},
                    "bbox_2d": [f["x"], f["y"], f["x"] + f["width"], f["y"] + f["height"]]})
    return out


def score_page(guess, truth):
    g, t = boxes(guess), boxes(truth)
    right = total = 0
    for a, b in match(g, t):
        keys = set(a["properties"]) | set(b["properties"])
        total += len(keys)
        right += sum(same(a["properties"].get(k), b["properties"].get(k)) for k in keys)
    return {
        "elements": score(g, t)["f1"],
        "properties": round(right / total, 3) if total else 1.0,
        "background": int(same(guess.get("background"), truth.get("background"))),
    }
