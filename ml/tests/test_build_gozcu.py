import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from build_gozcu import gozcu_answer  # noqa: E402


def el(type, bbox, text=None):
    return {"id": "x", "type": type, "bbox": bbox, "text": text, "clickable": False}


def test_answer_uses_qwen_scale_and_reading_order():
    screen = {"elements": [
        el("button", [0.1, 0.5, 0.9, 0.6], "Devam et"),
        el("text", [0.08, 0.1, 0.6, 0.15], "Hoş geldin"),
    ]}
    assert gozcu_answer(screen) == [
        {"label": "text", "bbox_2d": [80, 100, 600, 150], "text": "Hoş geldin"},
        {"label": "button", "bbox_2d": [100, 500, 900, 600], "text": "Devam et"},
    ]


def test_answer_skips_empty_text():
    screen = {"elements": [el("image", [0.0, 0.0, 1.0, 0.3])]}
    assert gozcu_answer(screen) == [{"label": "image", "bbox_2d": [0, 0, 1000, 300]}]
