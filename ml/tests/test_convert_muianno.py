import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from convert_muianno import convert_screen, map_type  # noqa: E402


def test_map_type_merges_and_ignores_case():
    assert map_type("Plain Text") == "text"
    assert map_type("Clickable text") == "text"
    assert map_type("Icon") == "symbol"
    assert map_type("Tab") is None          # sekme barının parçası, atılır
    assert map_type("Checkbox") == "unknown"


def raw(elements):
    return {
        "metadata": {"screen_id": "1"},
        "image_info": {"width": 800, "height": 1600},
        "annotations": {"elements": elements},
    }


def test_convert_normalizes_and_keeps_text():
    el = {"id": "7", "type": "Button", "bbox": {"x": 80, "y": 400, "w": 400, "h": 160},
          "text": "Giriş", "isClickable": True}
    out = convert_screen(raw([el]), "0001")
    assert out["screen_id"] == "0001"
    assert out["elements"] == [
        {"id": "7", "type": "button", "bbox": [0.1, 0.25, 0.6, 0.35], "text": "Giriş", "clickable": True}
    ]


def test_convert_clips_and_drops_empty_and_tabs():
    els = [
        {"id": "1", "type": "Image", "bbox": {"x": -10, "y": 1500, "w": 900, "h": 200}},  # taşan
        {"id": "2", "type": "Label", "bbox": {"x": 10, "y": 10, "w": 0, "h": 20}},       # alansız
        {"id": "3", "type": "Tab", "bbox": {"x": 0, "y": 0, "w": 50, "h": 50}},           # atılır
    ]
    out = convert_screen(raw(els), "0002")
    assert out["elements"] == [
        {"id": "1", "type": "image", "bbox": [0.0, 0.9375, 1.0, 1.0], "text": None, "clickable": False}
    ]


from convert_muianno import apply_fixes, merge_into_containers  # noqa: E402


def el(id, type, bbox, text=None):
    return {"id": id, "type": type, "bbox": bbox, "text": text, "clickable": False}


def test_merge_moves_child_text_into_button_and_drops_parts():
    els = [
        el("1", "button", [0.1, 0.5, 0.9, 0.6]),
        el("2", "symbol", [0.12, 0.52, 0.16, 0.58]),
        el("3", "text", [0.2, 0.52, 0.5, 0.58], "Continue"),
        el("5", "unknown", [0.6, 0.52, 0.65, 0.58]),     # spinner vb., butona katılır
        el("4", "text", [0.1, 0.7, 0.5, 0.75], "Outside"),
    ]
    out = merge_into_containers(els)
    assert [e["id"] for e in out] == ["1", "4"]
    assert out[0]["text"] == "Continue"


def test_merge_keeps_button_own_text_and_big_images():
    els = [
        el("1", "button", [0.0, 0.0, 1.0, 0.5], "Kart"),
        el("2", "image", [0.0, 0.0, 1.0, 0.4]),    # butonun çoğunu kaplıyor, kalır
        el("3", "text", [0.1, 0.42, 0.5, 0.48], "Alt yazı"),
    ]
    out = merge_into_containers(els)
    assert [e["id"] for e in out] == ["1", "2"]
    assert out[0]["text"] == "Kart"


def test_apply_fixes_retype_delete_group():
    els = [
        el("1", "textField", [0.1, 0.1, 0.5, 0.15], "Messaging"),
        el("2", "box", [0.0, 0.2, 1.0, 0.3]),
        el("3", "symbol", [0.1, 0.9, 0.2, 0.95]),
        el("4", "text", [0.8, 0.9, 0.9, 0.97], "Search"),
    ]
    fixes = {"retype": {"1": "text"}, "delete": ["2"],
             "group": [{"type": "tabBar", "ids": ["3", "4"]}]}
    out = apply_fixes(els, fixes)
    assert [(e["id"], e["type"]) for e in out] == [("1", "text"), ("g0", "tabBar")]
    assert out[1]["bbox"] == [0.0, 0.9, 1.0, 0.97]   # bar tam genişlik


def test_tab_bar_absorbs_its_items():
    els = [
        el("1", "tabBar", [0.0, 0.9, 1.0, 1.0]),
        el("2", "symbol", [0.1, 0.91, 0.2, 0.95]),
        el("3", "text", [0.1, 0.95, 0.2, 0.98], "Home"),
        el("4", "button", [0.45, 0.91, 0.55, 0.97]),
        el("5", "text", [0.8, 0.95, 0.9, 0.98], "Search"),
    ]
    out = merge_into_containers(els)
    assert [e["id"] for e in out] == ["1"]
    assert out[0]["text"] == "Home Search"


def test_text_field_absorbs_placeholder_and_icon():
    els = [
        el("1", "textField", [0.05, 0.16, 0.95, 0.21], "Search"),
        el("2", "symbol", [0.06, 0.17, 0.11, 0.2]),
        el("3", "text", [0.12, 0.17, 0.26, 0.2], "Search"),
        el("4", "image", [0.8, 0.165, 0.94, 0.205]),     # görsel kalır
    ]
    out = merge_into_containers(els)
    assert [e["id"] for e in out] == ["1", "4"]


def test_ocr_fills_only_empty_text():
    els = [
        {"id": "1", "type": "Label", "bbox": {"x": 80, "y": 400, "w": 400, "h": 40}},
        {"id": "2", "type": "Label", "bbox": {"x": 80, "y": 600, "w": 400, "h": 40}, "text": "Elle"},
    ]
    out = convert_screen(raw(els), "0003", ocr={"1": "Okunan", "2": "Yanlış"})
    assert [e["text"] for e in out["elements"]] == ["Okunan", "Elle"]
