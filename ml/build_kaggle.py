"""Kaggle'a yüklenecek klasörü hazırlar.

Kullanım:
    python build_kaggle.py <veri_seti_klasörü> <muianno_klasörü> <çıktı_klasörü>

İçine: kullanılan 995 görselin yarı boyutlu kopyası (414×896; kutular 0-1000 ölçeğinde
olduğu için boyut değişince bozulmaz, T4'ün belleğine de bu sığar), 9 eğitim dosyası,
split.json ve gozcu_metric.py. Lisans gereği atıf için LICENSE.txt da eklenir.
"""
import shutil
import sys
from pathlib import Path

from PIL import Image

ATTRIBUTION = """Görseller ve etiketler: MUIAnno iOS-1K Mobile UI Dataset, CC BY-NC 4.0.
https://creativecommons.org/licenses/by-nc/4.0/
Etiketler PaperCraft için elle düzeltildi, eksik yazılar Apple Vision ile dolduruldu.
Ticari olmayan, kişisel kullanım içindir.
"""


def main(source, muianno, out):
    source, muianno, out = Path(source), Path(muianno), Path(out)
    images = out / "images"
    images.mkdir(parents=True, exist_ok=True)
    ids = [p.stem for p in sorted((muianno / "gozcu").glob("[0-9][0-9][0-9][0-9].json"))]
    for i in ids:
        with Image.open(source / "images" / f"{i}.png") as img:
            img.convert("RGB").resize((img.width // 2, img.height // 2)).save(images / f"{i}.png")
    for f in (muianno / "train").iterdir():
        shutil.copy(f, out / f.name)
    shutil.copy(Path(__file__).with_name("gozcu_metric.py"), out / "gozcu_metric.py")
    (out / "LICENSE.txt").write_text(ATTRIBUTION)
    print(f"{len(ids)} görsel + eğitim dosyaları -> {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3])
