"""Mimar (2. adım): Gözcü'nün öğe listesini kurallarla düzene sokar. Yapay zekâ değil, koddur.

Denemede (results.md, 2026-12-05) eğitilmiş model bu kuralları geçemedi; aynı sonucu bu kod
anında ve GPU'suz veriyor. Usta'nın eğitim verisi de bu kodla üretildiği için uygulamada
Gözcü'nün cevabı buradan geçip Usta'ya gider.

  - aynı öğe iki kez geldiyse birini atar,
  - birbirine 10 birimden (%1) yakın sol/sağ kenarları aynı çizgiye çeker,
  - aynı türde, boyları birbirine yakın öğeleri aynı boya getirir,
  - üst barı ve sekme barını tam genişliğe yayar,
  - yukarıdan aşağı, soldan sağa sıralar.
"""
from gozcu_metric import iou

TOLERANCE = 10          # 0-1000 ölçeğinde, ekranın %1'i
BARS = ("navigationBar", "tabBar")


def snap(values):
    """Birbirine yakın sayıları ortalamalarına çeker. {eski: yeni} döner."""
    result, group = {}, []
    for v in sorted(set(values)) + [None]:
        if group and (v is None or v - group[0] > TOLERANCE):
            mean = round(sum(group) / len(group))
            result.update({g: mean for g in group})
            group = []
        if v is not None:
            group.append(v)
    return result


def tidy(items):
    """Gözcü listesi ([{label, bbox_2d, text?}], 0-1000) -> düzenlenmiş liste."""
    kept = []
    for e in items:  # tekrarları at
        if not any(o["label"] == e["label"] and o.get("text") == e.get("text")
                   and iou(o["bbox_2d"], e["bbox_2d"]) > 0.7 for o in kept):
            kept.append({**e, "bbox_2d": list(e["bbox_2d"])})

    body = [e for e in kept if e["label"] not in BARS]
    lefts = snap([e["bbox_2d"][0] for e in body])
    rights = snap([e["bbox_2d"][2] for e in body])
    for e in body:
        b = e["bbox_2d"]
        if lefts[b[0]] < rights[b[2]]:
            b[0], b[2] = lefts[b[0]], rights[b[2]]

    for label in {e["label"] for e in body}:  # aynı türde benzer boylar eşitlenir
        same = [e for e in body if e["label"] == label]
        heights = snap([e["bbox_2d"][3] - e["bbox_2d"][1] for e in same])
        for e in same:
            b = e["bbox_2d"]
            b[3] = b[1] + heights[b[3] - b[1]]

    for e in kept:
        if e["label"] in BARS:
            e["bbox_2d"][0], e["bbox_2d"][2] = 0, 1000
    return sorted(kept, key=lambda e: (e["bbox_2d"][1], e["bbox_2d"][0]))
