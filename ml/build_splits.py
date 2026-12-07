"""Ekranları ders/ara sınav/final (train/val/test) diye ayırır ve 3 ajanın eğitim dosyalarını yazar.

Kullanım:
    python build_splits.py <muianno_klasörü>

<muianno>/gozcu, mimar, usta klasörlerini okur; <muianno>/train/ altına 6 dosya yazar:
gozcu_train.jsonl, gozcu_val.jsonl, ..., usta_test.jsonl ve hangi ekranın nerede olduğunu split.json'a.
Mimar yapay zekâ değil kod olduğu için (mimar.py) onun eğitim dosyası yok.

Veri setinde uygulama adı yok; aynı uygulamanın ekranları art arda numaralı olduğu için
ekranlar 10'arlı bloklar (0001-0010, 0011-0020, ...) halinde dağıtılır. Böylece bir
uygulama hem derste hem finalde olmaz. Görsel yolları veri seti klasörüne göredir.
"""
import json
import random
import sys
from pathlib import Path

BLOCK = 10
RATIOS = (("train", 0.70), ("val", 0.15), ("test", 0.15))

GOZCU_PROMPT = ("Bu iOS ekranındaki arayüz öğelerini listele. Her öğe için label, "
                "bbox_2d (0-1000) ve varsa text ver. JSON dizi olarak cevap ver.")
USTA_PROMPT = ("Bu ekranı ve öğe listesini PaperCraft sayfa JSON'una çevir "
               "(background ve elements; her öğede type, frame, properties).\n")


def compact(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


def split_screens(ids, seed=42):
    """{ekran_id: "train" | "val" | "test"}; aynı 10'luk bloktaki ekranlar aynı grupta."""
    blocks = sorted({(int(i) - 1) // BLOCK for i in ids})
    random.Random(seed).shuffle(blocks)
    group, start = {}, 0
    for n, (name, ratio) in enumerate(RATIOS):
        end = len(blocks) if n == len(RATIOS) - 1 else start + round(len(blocks) * ratio)
        group.update({b: name for b in blocks[start:end]})
        start = end
    return {i: group[(int(i) - 1) // BLOCK] for i in sorted(ids)}


def chat(user_content, answer):
    return {"messages": [
        {"role": "user", "content": user_content},
        {"role": "assistant", "content": [{"type": "text", "text": compact(answer)}]},
    ]}


def image(screen_id):
    return {"type": "image", "image": f"images/{screen_id}.png"}


def gozcu_sample(screen_id, answer):
    return chat([image(screen_id), {"type": "text", "text": GOZCU_PROMPT}], answer)


def usta_sample(screen_id, items, page):
    return chat([image(screen_id), {"type": "text", "text": USTA_PROMPT + compact(items)}], page)


def main(root):
    root = Path(root)
    out = root / "train"
    out.mkdir(exist_ok=True)
    ids = [p.stem for p in sorted((root / "gozcu").glob("[0-9][0-9][0-9][0-9].json"))]
    split = split_screens(ids)
    (out / "split.json").write_text(json.dumps(split, indent=1))
    files = {(agent, name): open(out / f"{agent}_{name}.jsonl", "w", encoding="utf-8")
             for agent in ("gozcu", "usta") for name, _ in RATIOS}
    try:
        for i in ids:
            read = lambda agent: json.loads((root / agent / f"{i}.json").read_text())  # noqa: E731
            for agent, sample in (("gozcu", gozcu_sample(i, read("gozcu"))),
                                  ("usta", usta_sample(i, read("mimar")["output"], read("usta")))):
                files[(agent, split[i])].write(compact(sample) + "\n")
    finally:
        for f in files.values():
            f.close()
    counts = {name: list(split.values()).count(name) for name, _ in RATIOS}
    print(f"{len(ids)} ekran {counts} -> {out}")


if __name__ == "__main__":
    main(sys.argv[1])
