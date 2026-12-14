import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from build_mimar import add_noise  # noqa: E402
from mimar import tidy as mimar_answer  # noqa: E402


def item(label, box, text=None):
    out = {"label": label, "bbox_2d": box}
    if text:
        out["text"] = text
    return out


def test_aligns_close_edges_and_equal_row_heights():
    answer = [
        item("button", [45, 700, 950, 760], "Google"),
        item("button", [52, 772, 946, 828], "Apple"),     # kenarlar 7 ve 4 kaymış, boy 56
    ]
    out = mimar_answer(answer)
    assert [e["bbox_2d"] for e in out] == [[48, 700, 948, 758], [48, 772, 948, 830]]


def test_drops_duplicates_and_sorts():
    answer = [
        item("text", [100, 500, 400, 530], "Alt"),
        item("text", [100, 100, 400, 130], "Üst"),
        item("text", [102, 101, 401, 131], "Üst"),       # aynı öğe iki kez
    ]
    out = mimar_answer(answer)
    assert [e["text"] for e in out] == ["Üst", "Alt"]


def test_bars_span_full_width():
    out = mimar_answer([item("tabBar", [3, 920, 990, 1000]), item("navigationBar", [10, 50, 995, 100])])
    assert [e["bbox_2d"] for e in out] == [[0, 50, 1000, 100], [0, 920, 1000, 1000]]


def test_noise_is_small_and_repeatable():
    answer = [item("button", [100, 500, 900, 560], "Ok")]
    a = add_noise(answer, random.Random(1))
    b = add_noise(answer, random.Random(1))
    assert a == b
    for v, n in zip(answer[0]["bbox_2d"], a[0]["bbox_2d"]):
        assert abs(v - n) <= 8
    assert answer[0]["bbox_2d"] == [100, 500, 900, 560]   # asıl cevap bozulmaz
