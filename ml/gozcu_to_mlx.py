"""Kaggle'da (PEFT) eğitilen Gözcü LoRA'sını mlx-vlm'in okuduğu biçime çevirir.

Kullanım:
    .venv-mlx/bin/python gozcu_to_mlx.py <peft_klasörü> <çıktı_klasörü>

Farklar:
  ad:     base_model.model.model.language_model.X -> language_model.model.X
          base_model.model.model.visual.X         -> vision_tower.X
  matris: PEFT lora_A (r, giriş), lora_B (çıkış, r)
          MLX  lora_a (giriş, r), lora_b (r, çıkış)  -> ikisi de ters çevrilir (.T)
  ölçek:  lora_alpha / r
"""
import json
import sys
from pathlib import Path

import mlx.core as mx

PREFIXES = {
    "base_model.model.model.language_model.": "language_model.model.",
    "base_model.model.model.visual.": "vision_tower.",
}
PARTS = {".lora_A.weight": ".lora_a", ".lora_B.weight": ".lora_b"}


def mlx_name(peft_name):
    for old, new in PREFIXES.items():
        if peft_name.startswith(old):
            name = new + peft_name[len(old):]
            break
    else:
        raise ValueError(f"tanınmayan katman: {peft_name}")
    for old, new in PARTS.items():
        if name.endswith(old):
            return name[: -len(old)] + new
    raise ValueError(f"lora_A/lora_B değil: {peft_name}")


def convert(peft_weights, rank, alpha):
    weights = {mlx_name(k): v.T for k, v in peft_weights.items()}
    keys = sorted({k.rsplit(".", 1)[0] for k in weights})
    config = {
        "fine_tune_type": "lora",
        "lora_parameters": {"rank": rank, "dropout": 0.0, "scale": alpha / rank, "keys": keys},
    }
    return weights, config


def main(source, out):
    source, out = Path(source), Path(out)
    peft = json.loads((source / "adapter_config.json").read_text())
    weights, config = convert(mx.load(str(source / "adapter_model.safetensors")), peft["r"], peft["lora_alpha"])
    out.mkdir(parents=True, exist_ok=True)
    mx.save_safetensors(str(out / "adapters.safetensors"), weights)
    (out / "adapter_config.json").write_text(json.dumps(config, indent=2))
    print(f"{len(config['lora_parameters']['keys'])} katman, {len(weights)} matris -> {out}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
