"""Gözcü'nün cevabını doğru cevapla karşılaştırıp puan verir.

Bir tahmin, türü aynı ve kutusu doğru öğeyle en az %50 örtüşüyorsa (IoU >= 0.5) doğru sayılır.
Her doğru öğe en fazla bir tahminle eşleşir.
  precision: söylediklerinin ne kadarı doğru (uydurma az mı?)
  recall:    ekrandakilerin ne kadarını buldu (kaçırma az mı?)
  f1:        ikisinin dengeli ortalaması; tek sayı istersek bu.
"""
import json
import re


def iou(a, b):
    w = min(a[2], b[2]) - max(a[0], b[0])
    h = min(a[3], b[3]) - max(a[1], b[1])
    if w <= 0 or h <= 0:
        return 0.0
    cut = w * h
    return cut / ((a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - cut)


def parse_answer(text):
    """Modelin yazdığı metinden öğe listesini çıkarır; okunamazsa None."""
    match = re.search(r"\[.*\]", text, re.S)
    try:
        items = json.loads(match.group(0)) if match else None
    except json.JSONDecodeError:
        return None
    if not isinstance(items, list):
        return None
    return [i for i in items if isinstance(i, dict) and len(i.get("bbox_2d") or []) == 4]


def match(guess, truth, threshold=0.5):
    """Eşleşen (tahmin, doğru) çiftleri: türü aynı, kutusu en çok örtüşen; her doğru öğe bir kez."""
    used, pairs = set(), []
    for g in guess:
        best, best_iou = None, threshold
        for n, t in enumerate(truth):
            if n not in used and t["label"] == g.get("label"):
                value = iou(g["bbox_2d"], t["bbox_2d"])
                if value >= best_iou:
                    best, best_iou = n, value
        if best is not None:
            used.add(best)
            pairs.append((g, truth[best]))
    return pairs


def score(guess, truth, threshold=0.5):
    hits = len(match(guess, truth, threshold))
    precision = hits / len(guess) if guess else 0.0
    recall = hits / len(truth) if truth else 0.0
    f1 = 2 * precision * recall / (precision + recall) if hits else 0.0
    return {"precision": round(precision, 3), "recall": round(recall, 3), "f1": round(f1, 3)}
