"""Her ekranın Mimar'dan geçmiş (düzenlenmiş) listesini yazar; Usta'nın girdisi budur.

Kullanım:
    python build_mimar.py <gozcu_klasörü> <çıktı_klasörü>

Mimar kuralları mimar.py'de (yapay zekâ değil, kod). output = temiz etiketin düzenlenmiş hali.
input = Gözcü'nün küçük hatalarını taklit eden "gürültülü" liste; Mimar'ı ölçmek için durur.
"""
import json
import random
import sys
from pathlib import Path

from mimar import tidy


def add_noise(answer, rng):
    """Gözcü'nün hatalarını taklit eder: kutular ±8 kayar, ara sıra bir öğe iki kez gelir."""
    def shake(e):
        b = [min(max(v + rng.randint(-8, 8), 0), 1000) for v in e["bbox_2d"]]
        b[2], b[3] = max(b[2], b[0] + 1), max(b[3], b[1] + 1)
        return {**e, "bbox_2d": b}

    noisy = []
    for e in answer:
        noisy.append(shake(e))
        if rng.random() < 0.05:
            noisy.append(shake(e))
    return noisy


def main(gozcu, out):
    gozcu, out = Path(gozcu), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    files = sorted(gozcu.glob("[0-9][0-9][0-9][0-9].json"))
    for path in files:
        answer = json.loads(path.read_text())
        rng = random.Random(int(path.stem))  # her ekran hep aynı gürültüyü alır
        pair = {"input": add_noise(answer, rng), "output": tidy(answer)}
        (out / path.name).write_text(json.dumps(pair, ensure_ascii=False))
    print(f"{len(files)} Mimar örneği -> {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
