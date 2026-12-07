import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from build_usta import Pixels, text_style, usta_page  # noqa: E402


def screen_image():
    """Beyaz sayfa, ortada mavi bir buton, butonun içinde beyaz yazı."""
    img = Image.new("RGB", (400, 800), "#FFFFFF")
    pen = ImageDraw.Draw(img)
    pen.rectangle([40, 400, 360, 460], fill="#007AFF")
    pen.rectangle([150, 420, 250, 440], fill="#FFFFFF")
    pen.rectangle([40, 100, 200, 130], fill="#222222")   # siyah yazı
    return img


def test_page_has_background_frames_and_colors():
    items = [
        {"label": "text", "bbox_2d": [100, 125, 500, 163], "text": "Hoş geldin"},
        {"label": "button", "bbox_2d": [100, 500, 900, 575], "text": "Devam et"},
        {"label": "unknown", "bbox_2d": [0, 900, 100, 950]},
    ]
    page = usta_page(items, Pixels(screen_image()))
    assert page["background"] == "#FFFFFF"
    text, button = page["elements"]        # unknown PaperCraft'a girmez
    assert text["type"] == "text"
    assert text["frame"] == {"x": 0.1, "y": 0.125, "width": 0.4, "height": 0.038}
    assert text["properties"]["text"] == "Hoş geldin"
    assert button["properties"] == {"text": "Devam et", "fill": "filled",
                                    "fillColor": "#007AFF", "contentColor": "#FFFFFF"}


def test_button_on_page_color_is_plain():
    items = [{"label": "button", "bbox_2d": [100, 110, 700, 175], "text": "Atla"}]  # çoğu beyaz
    button = usta_page(items, Pixels(screen_image()))["elements"][0]
    assert button["properties"]["fill"] == "plain"
    assert button["properties"]["fillColor"] == "#222222"   # yalın butonda ana renk yazının rengi


def test_text_style_fits_lines():
    assert text_style("Welcome", width_pt=200, height_pt=41) == "largeTitle"
    assert text_style("Sign in", width_pt=100, height_pt=22) == "body"
    assert text_style("x" * 100, width_pt=350, height_pt=63) == "body"   # 3 satırlık paragraf
    assert text_style("Terms", width_pt=60, height_pt=10) == "caption"
