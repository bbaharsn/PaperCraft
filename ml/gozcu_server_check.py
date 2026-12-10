"""Yerel Gözcü sunucusuna bir test ekranı gönderir, cevabı puanlar.

Önce sunucuyu aç (README'deki "Gözcü sunucusu" komutu), sonra:
    .venv-mlx/bin/python gozcu_server_check.py 0031 [--url http://127.0.0.1:8080]

Uygulama da sunucuyla aynı biçimde konuşacak: görsel 621x1344'e küçültülür,
PNG + base64 olarak "image_url" içinde, eğitimdeki prompt'la gönderilir.
"""
import argparse
import base64
import io
import json
import time
import urllib.request

from PIL import Image

from gozcu_metric import parse_answer, score
from gozcu_mlx import IMAGES, SIZE, TEST


def ask(url, model, image, prompt):
    png = io.BytesIO()
    image.save(png, format="PNG")
    body = {
        "model": model,
        "temperature": 0.0,
        "max_tokens": 3000,
        "messages": [{"role": "user", "content": [
            {"type": "image_url", "image_url": {"url": "data:image/png;base64," + base64.b64encode(png.getvalue()).decode()}},
            {"type": "text", "text": prompt},
        ]}],
    }
    request = urllib.request.Request(f"{url}/v1/chat/completions", json.dumps(body).encode(),
                                     {"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=600) as response:
        return json.load(response)["choices"][0]["message"]["content"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("number")
    parser.add_argument("--url", default="http://127.0.0.1:8080")
    args = parser.parse_args()

    with urllib.request.urlopen(f"{args.url}/health", timeout=10) as response:
        health = json.load(response)
    model = health.get("loaded_model")

    sample = next(s for s in map(json.loads, TEST.open())
                  if s["messages"][0]["content"][0]["image"] == f"images/{args.number}.png")
    prompt = sample["messages"][0]["content"][1]["text"]
    truth = json.loads(sample["messages"][1]["content"][0]["text"])
    image = Image.open(IMAGES / f"{args.number}.png").convert("RGB").resize(SIZE)

    start = time.time()
    raw = ask(args.url, model, image, prompt)
    guess = parse_answer(raw)
    print(raw)
    print("---")
    print(f"model {model}, eklenti {health.get('loaded_adapter')}, {time.time() - start:.0f} sn")
    print("okunamadı" if guess is None else score(guess, truth))


if __name__ == "__main__":
    main()
