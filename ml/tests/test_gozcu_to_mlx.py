import sys
from pathlib import Path

import pytest

mx = pytest.importorskip("mlx.core")  # yalnızca .venv-mlx ortamında çalışır

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from gozcu_to_mlx import convert, mlx_name  # noqa: E402


def test_names_follow_mlx_layout():
    assert mlx_name("base_model.model.model.language_model.layers.0.mlp.up_proj.lora_A.weight") \
        == "language_model.model.layers.0.mlp.up_proj.lora_a"
    assert mlx_name("base_model.model.model.visual.blocks.3.attn.qkv.lora_B.weight") \
        == "vision_tower.blocks.3.attn.qkv.lora_b"


def test_unknown_layer_is_rejected():
    with pytest.raises(ValueError):
        mlx_name("base_model.model.lm_head.lora_A.weight")


def test_matrices_are_transposed_and_scale_is_alpha_over_rank():
    peft = {
        "base_model.model.model.visual.blocks.0.attn.proj.lora_A.weight": mx.zeros((16, 1152)),
        "base_model.model.model.visual.blocks.0.attn.proj.lora_B.weight": mx.zeros((1152, 16)),
    }
    weights, config = convert(peft, rank=16, alpha=16)
    assert weights["vision_tower.blocks.0.attn.proj.lora_a"].shape == (1152, 16)
    assert weights["vision_tower.blocks.0.attn.proj.lora_b"].shape == (16, 1152)
    assert config["lora_parameters"]["scale"] == 1.0
    assert config["lora_parameters"]["keys"] == ["vision_tower.blocks.0.attn.proj"]
