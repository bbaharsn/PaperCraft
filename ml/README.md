# ml/ — Arayüz elemanı dedektörü

VINS veri setiyle bir YOLO modeli eğitiyoruz. Model, ekran görüntüsündeki butonları, metinleri vb. bulacak.

## 1. Kurulum

**Ne yapıyoruz:** `ml/` içinde ayrı bir Python ortamı (venv) kuruyoruz.
**Neden:** Sistem Python'u 3.9, ultralytics için eski. Ayrı ortam projeyi temiz tutar. `uv` hızlı bir kurulum aracı.

```bash
uv venv --python 3.12 ml/.venv          # yalnızca eski YOLO adımları için; artık kullanılmıyor
uv pip install --python ml/.venv/bin/python -r ml/requirements.txt
ml/.venv-mlx/bin/python -m pytest -q ml # testler (YOLO ortamı silindi; testler MLX ortamında çalışır, bkz. bölüm 6)
```

## 2. Etiket eşlemesi

**Ne yapıyoruz:** VINS'in etiketlerini bizim 8 sınıfa çeviriyoruz. Gerisini atıyoruz.
**Neden:** Uygulamamızda sadece bu 8 eleman var. Durum çubuğu (`UpperTaskBar`) gibi etiketler öğretmenin işine yaramaz.

| VINS | Bizim sınıf |
|---|---|
| Text | text |
| TextButton | button |
| EditText | textField |
| Image | image |
| BackgroundImage | atılır (ekranın tamamını kaplıyor, model "dev kutu = görsel" öğreniyordu) |
| Icon | symbol |
| Card | box |
| Toolbar | navigationBar |
| Switch | switch |

Ek kural: bir `textField` içinde %80'den fazla duran `text` (placeholder) ve bir `button` içindeki `symbol` atılır. Çünkü bunlar ayrı eleman değil, elemanın parçası.

```python
drop_nested([("textField",0,0,100,40), ("text",5,5,60,35)])  # -> sadece textField
```

## 3. Veriyi bölme (train / val / test)

**Ne yapıyoruz:** Resimleri %70 / %15 / %15 olarak üçe bölüyoruz (seed 42).
**Neden:** Model `train` ile öğrenir, `val` ile kendini ayarlar, `test` ile en sonda dürüstçe ölçülür. Seed sabit, böylece her çalıştırmada aynı bölme çıkar.

```bash
cd ml
.venv/bin/python convert_vins.py "$HOME/Downloads/All Dataset" data/
```

Çıktı `ml/data/{train,val,test}/{images,labels}/` altına yazılır (git'e girmez). Resimler kopyalanmaz, **symlink** olarak bağlanır: disk tasarrufu. Orijinal veri setine dokunulmaz.

> **iCloud tuzağı:** `Documents` iCloud ile eşitleniyorsa, veriyi yeniden ürettikten sonra iCloud eski bağlantıları `… 2.jpg` adıyla geri getirebilir. Bu kopyaların etiketi olmadığı için ölçümde precision yarıya düşer. Yeniden üretince kontrol et ve varsa sil:
> ```bash
> find data -name "* 2.*" -type l -delete && rm -f data/*/labels.cache
> ```

## 4. Eğitim ve metrikler

**Ne yapıyoruz:** `yolo11n` modelini VINS ekran görüntüleriyle eğitiyoruz, sonra test setinde ölçüyoruz.
**Neden:** Sıfırdan başlamak yerine **transfer learning** kullanıyoruz: `yolo11n.pt` zaten milyonlarca resimde "kenar, şekil, nesne" görmeyi öğrenmiş. Biz ona sadece "bu 8 arayüz elemanı şuna benzer" diyoruz. Daha az veri ve zamanla iyi sonuç verir.

```bash
cd ml
.venv/bin/python train.py            # tam eğitim, saatler sürer
.venv/bin/python train.py --smoke    # 1 dakikalık deneme
.venv/bin/python evaluate.py runs/detect/vins-2/weights/best.pt --split test
```

Çıktı `ml/runs/detect/vins/` altına yazılır (git'e girmez). Klasör zaten varsa YOLO `vins-2`, `vins-3`… diye yeni bir klasör açar; şu an uygulamadaki model `vins-2`. `weights/best.pt` en iyi modeldir.

### Eğitim ayarları

| Argüman | Anlamı |
|---|---|
| `epochs=50` | Veri setini en fazla 50 kez baştan sona görür |
| `patience=10` | 10 epoch boyunca val skoru artmazsa erken durur (ezberlemeyi engeller) |
| `imgsz=640` | Resimler 640 piksele ölçeklenir |
| `device="mps"` | Mac'in GPU'sunu kullanır (CPU'dan çok hızlı) |
| `fliplr=0.0` | Yatay çevirme kapalı: arayüzler sağ-sol simetrik değil, çevirirsek yanlış öğrenir |
| `perspective=0.0005` | Çok hafif perspektif bozulması (ekran görüntüsü biraz eğri çekilmiş gibi) |
| `hsv_v=0.4` | Parlaklık değişimi (açık/koyu tema) |
| `hsv_s=0.5` | Renk canlılığı değişimi |
| `degrees=2` | En fazla 2 derece döndürme |

Son beşi **augmentation**: aynı resmi küçük değişikliklerle göstererek modelin ezberlemesini önler.

### Metrikleri okumak

- **Precision:** "Bulduğum kutuların kaçı doğru?" Düşükse model fazla yanlış alarm veriyor.
- **Recall:** "Gerçek elemanların kaçını buldum?" Düşükse model eleman kaçırıyor.
- **mAP50:** Kutu gerçek kutuyla en az %50 örtüşürse doğru sayılır. Genel kalite skoru, 1'e yakın iyi.
- **mAP50-95:** Aynısı ama %50'den %95'e kadar sıkı eşiklerle. Kutunun ne kadar **hassas** oturduğunu ölçer, hep mAP50'den düşüktür.

```
text  precision 0.80  recall 0.75  mAP50 0.78  mAP50-95 0.55   # örnek satır
```

## 5. Core ML'e aktarma

```bash
.venv/bin/python export.py   # best.pt -> PaperCraft/Resources/ML/PaperCraftDetector.mlpackage
```

Eğitilmiş `best.pt`, iPhone'da çalışan Core ML formatına çevrilir. `nms=True` ile aynı yeri gösteren üst üste binen kutuları eleyen adım (NMS) modelin içine gömülür; böylece Swift tarafında bu temizliği yazmak gerekmez, Vision doğrudan temiz kutuları verir. Ultralytics Core ML çıktısını 80 sınıfa doldurur: etiket listesinde 8 gerçek sınıftan sonra `8`…`79` adlı sahte sınıflar bulunur, hiç tespit edilmezler.

## 6. Gözcü'yü Mac'te çalıştırmak (MLX)

**Ne yapıyoruz:** Kaggle'da eğitilen Gözcü'yü (Qwen3-VL-8B + LoRA) Apple'ın MLX altyapısıyla Mac'te çalıştırıyoruz.
**Neden:** Bulut GPU'ya gerek kalmaz; simülatördeki uygulama Gözcü'ye `localhost` üzerinden sorar. Temel Qwen ilk açılışta Hugging Face'ten kendiliğinden iner (`~/.cache/huggingface/hub/`).

```bash
uv venv --python 3.12 ml/.venv-mlx            # YOLO ortamından ayrı
uv pip install --python ml/.venv-mlx/bin/python mlx-vlm pytest
cd ml
# 1) Kaggle (PEFT) LoRA'sını MLX biçimine çevir
.venv-mlx/bin/python gozcu_to_mlx.py data/muianno/gozcu_tam_v2/gozcu_lora data/muianno/gozcu_tam_v2/gozcu_lora_mlx
# 2) Test ekranlarında dene, Kaggle sonucuyla karşılaştır
.venv-mlx/bin/python gozcu_mlx.py 0031 --adapter data/muianno/gozcu_tam_v2/gozcu_lora_mlx
.venv-mlx/bin/python gozcu_mlx.py --every 7 --model mlx-community/Qwen3-VL-8B-Instruct-8bit --adapter data/muianno/gozcu_tam_v2/gozcu_lora_mlx
```

Dönüşümde iki şey değişir: katman adları (`base_model.model.model.visual.X` → `vision_tower.X`) ve matris yönü (PEFT `lora_A (r, giriş)`, MLX `lora_a (giriş, r)`, yani `.T`).

### Gözcü sunucusu

`mlx-vlm`'in hazır sunucusu OpenAI biçiminde (`POST /v1/chat/completions`) konuşur. Telefon da erişebilsin diye `0.0.0.0`'a bağlanır.

```bash
.venv-mlx/bin/python -m mlx_vlm.server --host 0.0.0.0 --port 8080 \
  --model mlx-community/Qwen3-VL-8B-Instruct-8bit \
  --adapter-path data/muianno/gozcu_tam_v2/gozcu_lora_mlx
.venv-mlx/bin/python gozcu_server_check.py 0031   # başka terminalde: bir ekran gönder, puanla
```

> Ev ağındaki her cihaz erişebilir; yalnızca güvendiğin ağda aç. iPhone'da kartın "Gözcü adresi" düğmesine Mac'in adresini yaz (Sistem Ayarları › Wi-Fi › Ayrıntılar, ör. `192.168.1.24:8080`).

İstemci görseli **621×1344**'e küçültür (eğitim boyutu), PNG + base64 olarak `image_url` içinde ve eğitimdeki prompt'la gönderir: `temperature 0`, `max_tokens 3000`.
