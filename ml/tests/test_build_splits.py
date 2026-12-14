import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from build_splits import gozcu_sample, split_screens  # noqa: E402

IDS = [f"{n:04d}" for n in range(1, 1001) if n not in (100, 381)]


def test_split_covers_all_once_with_ratios():
    split = split_screens(IDS)
    assert set(split) == set(IDS)
    counts = {name: list(split.values()).count(name) for name in ("train", "val", "test")}
    assert counts["train"] > 680 and 140 < counts["val"] < 160 and 140 < counts["test"] < 160


def test_neighbours_stay_together_and_split_is_repeatable():
    split = split_screens(IDS)
    assert split["0687"] == split["0688"]          # aynı 10'luk blok (0681-0690)
    assert split == split_screens(list(reversed(IDS)))


def test_gozcu_sample_is_chat_with_image_and_answer():
    answer = [{"label": "button", "bbox_2d": [38, 369, 964, 416], "text": "Sign up"}]
    sample = gozcu_sample("0026", answer)
    user, assistant = sample["messages"]
    assert user["content"][0] == {"type": "image", "image": "images/0026.png"}
    assert json.loads(assistant["content"][0]["text"]) == answer
