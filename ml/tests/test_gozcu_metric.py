import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from gozcu_metric import parse_answer, score  # noqa: E402

TRUTH = [
    {"label": "text", "bbox_2d": [100, 100, 500, 150], "text": "Hoş geldin"},
    {"label": "button", "bbox_2d": [100, 500, 900, 560], "text": "Devam"},
]


def test_perfect_answer_scores_one():
    assert score(TRUTH, TRUTH) == {"precision": 1.0, "recall": 1.0, "f1": 1.0}


def test_wrong_label_and_far_box_do_not_count():
    guess = [
        {"label": "image", "bbox_2d": [100, 100, 500, 150]},     # tür yanlış
        {"label": "button", "bbox_2d": [100, 520, 900, 580]},    # IoU 0.5: sayılır
        {"label": "text", "bbox_2d": [0, 900, 100, 950]},        # öyle bir şey yok
    ]
    s = score(guess, TRUTH)
    assert s["precision"] == round(1 / 3, 3) and s["recall"] == 0.5


def test_parse_answer_handles_code_fence_and_garbage():
    assert parse_answer('```json\n[{"label":"text","bbox_2d":[1,2,3,4]}]\n```') == \
        [{"label": "text", "bbox_2d": [1, 2, 3, 4]}]
    assert parse_answer("bilmiyorum") is None
