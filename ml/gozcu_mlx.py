"""Gözcü'yü Mac'te MLX ile test ekranlarında dener ve Kaggle sonucuyla karşılaştırır.

Kullanım:
    .venv-mlx/bin/python gozcu_mlx.py 0031 [0032 ...] [--adapter <klasör>]
    .venv-mlx/bin/python gozcu_mlx.py --every 7 --adapter <klasör>   # her 7. test ekranı
    --model mlx-community/Qwen3-VL-8B-Instruct-8bit                 # başka temel model

Görseli eğitimdeki boyuta (621x1344) küçültür. Her ekran için puanı ve süreyi, sonunda
ortalamayı ve aynı ekranlarda Kaggle'daki (gozcu_tam_v2/sonuc.json) ortalamayı yazar.
"""
import argparse
import json
import time
from pathlib import Path

import mlx.core as mx
from mlx_vlm import generate, load
from mlx_vlm.prompt_utils import apply_chat_template
from PIL import Image

from gozcu_metric import parse_answer, score

MODEL = "mlx-community/Qwen3-VL-8B-Instruct-4bit"
IMAGES = Path.home() / "Desktop/iOS-1K-Mobile-UI-Dataset/images"
DATA = Path(__file__).parent / "data/muianno"
TEST = DATA / "train/gozcu_test.jsonl"
KAGGLE = DATA / "gozcu_tam_v2/sonuc.json"
SIZE = (621, 1344)


def mean(scores):
    return {k: round(sum(s[k] for s in scores) / len(scores), 3) for k in scores[0]}


def pick(samples, numbers, every):
    """(sıra, ekran_no, örnek) üçlüleri; sıra Kaggle sonucundaki yerdir."""
    rows = [(i, Path(s["messages"][0]["content"][0]["image"]).stem, s) for i, s in enumerate(samples)]
    if every:
        return rows[::every]
    chosen = [r for r in rows if r[1] in numbers]
    missing = set(numbers) - {r[1] for r in chosen}
    if missing:
        raise SystemExit(f"test setinde yok: {sorted(missing)}")
    return chosen


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("numbers", nargs="*")
    parser.add_argument("--every", type=int)
    parser.add_argument("--adapter")
    parser.add_argument("--model", default=MODEL)
    args = parser.parse_args()
    if not args.numbers and not args.every:
        parser.error("ekran numarası ya da --every ver")

    samples = [json.loads(line) for line in TEST.open()]
    chosen = pick(samples, args.numbers, args.every)
    model, processor = load(args.model, adapter_path=args.adapter)

    ours, theirs, sizes = [], [], []
    kaggle = json.loads(KAGGLE.read_text())["screens"]
    for index, number, sample in chosen:
        prompt = sample["messages"][0]["content"][1]["text"]
        truth = json.loads(sample["messages"][1]["content"][0]["text"])
        image = Image.open(IMAGES / f"{number}.png").convert("RGB").resize(SIZE)
        text = apply_chat_template(processor, model.config, prompt, num_images=1)

        start = time.time()
        result = generate(model, processor, text, [image], max_tokens=3000, temperature=0.0, verbose=False)
        seconds = time.time() - start

        raw = result.text if hasattr(result, "text") else result
        guess = parse_answer(raw)
        got = score(guess or [], truth)
        ours.append(got)
        theirs.append(kaggle[index]["score"])
        sizes.append(len(truth))
        if len(chosen) == 1:
            print(raw)
        note = " (okunamadı)" if guess is None else ""
        print(f"{number}: {len(truth)} öğe, f1 {got['f1']:.3f} (Kaggle {kaggle[index]['score']['f1']:.3f}), "
              f"{seconds:.0f} sn{note}", flush=True)

    print("---")
    for title, keep in (("hepsi", lambda n: True), ("sade <40", lambda n: n < 40), ("kalabalık >=40", lambda n: n >= 40)):
        picked = [i for i, n in enumerate(sizes) if keep(n)]
        if picked:
            print(f"{title} ({len(picked)} ekran)")
            print(f"  Mac   : {mean([ours[i] for i in picked])}")
            print(f"  Kaggle: {mean([theirs[i] for i in picked])}")
    print(f"en yüksek bellek {mx.get_peak_memory() / 2**30:.1f} GB")


if __name__ == "__main__":
    main()
