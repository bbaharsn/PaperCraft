import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from usta_metric import parse_page, score_page  # noqa: E402

TRUTH = {"background": "#FFFFFF", "elements": [
    {"type": "text", "frame": {"x": 0.1, "y": 0.1, "width": 0.4, "height": 0.05},
     "properties": {"text": "Hoş geldin", "textStyle": "title", "contentColor": "#000000"}},
    {"type": "button", "frame": {"x": 0.1, "y": 0.5, "width": 0.8, "height": 0.06},
     "properties": {"text": "Devam", "fill": "filled", "fillColor": "#0A84FF"}},
]}


def test_perfect_page_scores_one():
    assert score_page(TRUTH, TRUTH) == {"elements": 1.0, "properties": 1.0, "background": 1}


def test_close_color_counts_wrong_style_does_not():
    guess = {"background": "#F8F8F8", "elements": [
        {"type": "text", "frame": {"x": 0.1, "y": 0.1, "width": 0.4, "height": 0.05},
         "properties": {"text": "Hoş geldin", "textStyle": "body", "contentColor": "#101010"}},
    ]}
    s = score_page(guess, TRUTH)
    assert s["background"] == 1                      # #F8F8F8 beyaza yakın
    assert s["properties"] == round(2 / 3, 3)        # stil yanlış, yazı ve renk doğru
    assert s["elements"] == round(2 * 1 * 0.5 / 1.5, 3)


def test_parse_page_handles_fence_and_garbage():
    assert parse_page('```json\n{"background":"#000000","elements":[]}\n```') == \
        {"background": "#000000", "elements": []}
    assert parse_page("bilmiyorum") is None
    assert parse_page('{"background":"#000000"}') is None
