"""Kaggle'a yüklenecek klasörü hazırlar.

Kullanım:
    python build_kaggle.py <veri_seti_klasörü> <muianno_klasörü> <çıktı_klasörü> [--scale 0.75]

İçine: kullanılan 995 görselin küçültülmüş kopyası (varsayılan 3/4 = 621×1344; kutular 0-1000
ölçeğinde olduğu için boyut değişince bozulmaz), 9 eğitim dosyası, split.json ve gozcu_metric.py.
Lisans gereği atıf için LICENSE.txt da eklenir.

Gözcü ilk tam eğitimde (yarı boyut, 414×896) küçük ikonları ve kutuları kaçırdı. Bu yüzden
görseller daha büyük verilir ve kutu içeren ders ekranları gozcu_train.jsonl'de iki kez yer alır.
Ara sınav ve final dosyalarına dokunulmaz; puanlar önceki eğitimle karşılaştırılabilir kalır.
"""
import argparse
import json
import shutil
from pathlib import Path

from PIL import Image

ATTRIBUTION = """Görseller ve etiketler: MUIAnno iOS-1K Mobile UI Dataset, CC BY-NC 4.0.
https://creativecommons.org/licenses/by-nc/4.0/
Etiketler PaperCraft için elle düzeltildi, eksik yazılar Apple Vision ile dolduruldu.
Ticari olmayan, kişisel kullanım içindir.
"""


def has_label(line, label):
    """Bir gozcu_*.jsonl satırının doğru cevabında bu türden öğe var mı?"""
    answer = json.loads(json.loads(line)["messages"][1]["content"][0]["text"])
    return any(e["label"] == label for e in answer)


def repeat_screens_with(lines, label="box"):
    """Bu türü içeren ekranları listenin sonuna bir kez daha ekler (eğitimde iki kat görülsünler)."""
    return lines + [line for line in lines if has_label(line, label)]


def main(source, muianno, out, scale):
    source, muianno, out = Path(source), Path(muianno), Path(out)
    images = out / "images"
    images.mkdir(parents=True, exist_ok=True)
    ids = [p.stem for p in sorted((muianno / "gozcu").glob("[0-9][0-9][0-9][0-9].json"))]
    for i in ids:
        with Image.open(source / "images" / f"{i}.png") as img:
            size = (round(img.width * scale), round(img.height * scale))
            img.convert("RGB").resize(size, Image.LANCZOS).save(images / f"{i}.png")
    for f in (muianno / "train").iterdir():
        shutil.copy(f, out / f.name)
    train = (out / "gozcu_train.jsonl").read_text().splitlines()
    repeated = repeat_screens_with(train)
    (out / "gozcu_train.jsonl").write_text("\n".join(repeated) + "\n")
    shutil.copy(Path(__file__).with_name("gozcu_metric.py"), out / "gozcu_metric.py")
    (out / "LICENSE.txt").write_text(ATTRIBUTION)
    print(f"{len(ids)} görsel (ölçek {scale}) + eğitim dosyaları -> {out}")
    print(f"Gözcü ders: {len(train)} ekran, kutulular tekrarlanınca {len(repeated)}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source")
    parser.add_argument("muianno")
    parser.add_argument("out")
    parser.add_argument("--scale", type=float, default=0.75)
    args = parser.parse_args()
    main(args.source, args.muianno, args.out, args.scale)
