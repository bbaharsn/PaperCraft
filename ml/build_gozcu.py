"""Gözcü (1. ajan) için ekran başına "doğru cevap" dosyası yazar.

Kullanım:
    python build_gozcu.py <labels_klasörü> <çıktı_klasörü>

Cevap, Qwen'in kendi kutu biçimidir: bbox_2d = [sol, üst, sağ, alt], 0-1000 arası
tam sayı. Öğeler okuma sırasında (yukarıdan aşağı, soldan sağa) dizilir, model
her seferinde aynı sırayı öğrensin diye.
"""
import json
import sys
from pathlib import Path


def gozcu_answer(screen):
    answer = []
    for e in sorted(screen["elements"], key=lambda e: (e["bbox"][1], e["bbox"][0])):
        item = {"label": e["type"], "bbox_2d": [round(v * 1000) for v in e["bbox"]]}
        if e["text"]:
            item["text"] = e["text"]
        answer.append(item)
    return answer


def main(labels, out):
    labels, out = Path(labels), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    files = sorted(labels.glob("[0-9][0-9][0-9][0-9].json"))
    for path in files:
        screen = json.loads(path.read_text())
        (out / path.name).write_text(json.dumps(gozcu_answer(screen), ensure_ascii=False))
    print(f"{len(files)} Gözcü cevabı -> {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
