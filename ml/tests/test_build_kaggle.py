import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from build_kaggle import has_label, repeat_screens_with  # noqa: E402


def line(screen, labels):
    answer = json.dumps([{"label": l, "bbox_2d": [0, 0, 10, 10]} for l in labels])
    return json.dumps({"messages": [
        {"role": "user", "content": [{"type": "image", "image": f"images/{screen}.png"}]},
        {"role": "assistant", "content": [{"type": "text", "text": answer}]},
    ]})


def test_has_label_reads_the_answer():
    assert has_label(line("0001", ["text", "box"]), "box")
    assert not has_label(line("0002", ["text"]), "box")


def test_screens_with_boxes_are_repeated_once_at_the_end():
    a, b, c = line("0001", ["box"]), line("0002", ["text"]), line("0003", ["box", "text"])
    assert repeat_screens_with([a, b, c]) == [a, b, c, a, c]
