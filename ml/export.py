"""Eğitilmiş YOLO ağırlıklarını Core ML modeline çevirir ve uygulamaya kopyalar.

Kullanım:
    .venv/bin/python export.py                    # runs/detect/vins-2/weights/best.pt
    .venv/bin/python export.py yol/baska.pt
"""
import argparse
import shutil
from pathlib import Path

from ultralytics import YOLO

HERE = Path(__file__).resolve().parent
DEFAULT_WEIGHTS = HERE / "runs" / "detect" / "vins-2" / "weights" / "best.pt"
APP_MODEL = HERE.parent / "PaperCraft" / "Resources" / "ML" / "PaperCraftDetector.mlpackage"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("weights", nargs="?", default=str(DEFAULT_WEIGHTS))
    args = parser.parse_args()

    exported = Path(YOLO(args.weights).export(format="coreml", nms=True, imgsz=640))
    APP_MODEL.parent.mkdir(parents=True, exist_ok=True)
    if APP_MODEL.exists():
        shutil.rmtree(APP_MODEL)
    shutil.copytree(exported, APP_MODEL)
    print(f"Kopyalandı: {APP_MODEL}")


if __name__ == "__main__":
    main()
