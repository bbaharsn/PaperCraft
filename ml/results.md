# Sonuçlar

## Eğitim 1 — 2026-11-25

- **Model:** YOLO11n (transfer learning), `runs/detect/vins/weights/best.pt`
- **Veri:** VINS, 4.807 görsel → eğitim 3.364 / kontrol 721 / sınav 722 (seed 42)
- **Ayarlar:** 50 tur (erken durmadı), `imgsz=640`, `device=mps` (Apple M2), yaklaşık 3,5 saat
- **Çoğaltma:** `fliplr=0`, `perspective=0.0005`, `hsv_v=0.4`, `hsv_s=0.5`, `degrees=2`

### Sınav seti (722 görsel, model hiç görmedi)

| sınıf | örnek | precision | recall | mAP50 | mAP50-95 |
|---|---|---|---|---|---|
| text | 4415 | 0.926 | 0.953 | 0.966 | 0.847 |
| button | 731 | 0.953 | 0.988 | 0.989 | 0.973 |
| textField | 363 | 0.964 | 0.931 | 0.977 | 0.868 |
| image | 1458 | 0.854 | 0.870 | 0.929 | 0.872 |
| symbol | 1905 | 0.895 | 0.909 | 0.946 | 0.803 |
| box | 38 | 1.000 | 0.417 | 0.668 | 0.602 |
| navigationBar | 36 | 0.612 | 0.833 | 0.808 | 0.776 |
| switch | 35 | 0.967 | 0.848 | 0.983 | 0.920 |
| **tümü** | | **0.896** | **0.844** | **0.908** | **0.833** |

### Yorum

- Bol örnekli sınıflar (text, button, textField) çok iyi: mAP50 0.97 ve üstü.
- **box zayıf:** Model bulduğu kutularda hiç yanılmıyor (precision 1.0) ama gerçek kartların yarısından fazlasını kaçırıyor (recall 0.42). Sebebi eğitimde sadece 168 örnek olması.
- **navigationBar orta:** Çoğunu buluyor (recall 0.83) ama sık sık yanlış yere de nav bar diyor (precision 0.61).
- **switch beklenenden iyi:** 232 örneğe rağmen 0.98. Switch'in şekli çok belirgin olduğu için kolay öğrenildi.
- Sınavdaki az örnekli sınıflarda yaklaşık 35 örnek var, bu yüzden o sayılar biraz oynak olabilir.

### CV için tek satır

> Trained a YOLO11n object detector on 4.8k UI screenshots (VINS) to recognise 8 UI element types; 0.91 mAP50 / 0.83 mAP50-95 on a held-out test set, exported to Core ML for on-device inference.

## Eğitim 2 — 2026-11-27: arka plan görseli atıldı

**Neden:** Gerçek iPhone görsellerinde model ekranın tamamını "image" (bazen "box") diye işaretliyordu. Uygulamada bu, sayfanın arkasına dev bir görsel elemanı koyuyordu. Sebep veride: VINS'teki `BackgroundImage` etiketli 623 kutunun 602'si ekranın %60'ından büyük ve biz onu `image` sınıfına eşlemiştik.

**Değişiklik:** Tek değişken: `BackgroundImage` atıldı. Aynı bölme (seed 42), aynı ayarlar, 50 tur. Model `runs/detect/vins-2/weights/best.pt`.

### Sınav seti (aynı 722 görsel, yeni etiketlerle; iki model aynı ölçüde)

| sınıf | eski mAP50 | yeni mAP50 | eski recall | yeni recall |
|---|---|---|---|---|
| text | 0.966 | 0.964 | 0.953 | 0.962 |
| button | 0.989 | 0.988 | 0.988 | 0.986 |
| textField | 0.977 | 0.976 | 0.931 | 0.960 |
| image | 0.891 | **0.915** | 0.870 | 0.915 |
| symbol | 0.946 | 0.949 | 0.909 | 0.941 |
| box | 0.668 | **0.733** | 0.415 | 0.698 |
| navigationBar | 0.808 | 0.759 | 0.823 | 0.804 |
| switch | 0.983 | 0.917 | 0.848 | 0.857 |
| **tümü** | **0.903** | **0.900** | 0.842 | **0.890** |

(Eski modelin `image` skoru Eğitim 1'deki 0.929'dan düşük görünüyor, çünkü artık arka plan kutuları doğru cevap sayılmıyor.)

### Gerçek iPhone görselleri (7 adet: 4 ekran görüntüsü, 3 monitör fotoğrafı)

- Ekranın %60'ından büyük kutu: eski model **5 / 7** görselde, yeni model **0 / 7**.
- Yeni model ayrıca "Copy" butonunu ve "Show more" yazısını da buldu.

### Yorum

- Genel skor aynı kaldı, ama gerçek kullanımda en can sıkıcı hata tamamen kayboldu.
- Recall arttı, precision biraz düştü: model artık daha çok şey buluyor, arada biraz daha fazla yanlış da yapıyor.
- navigationBar ve switch biraz düştü. Sınavda bu sınıflardan sadece ~35 örnek var, bu yüzden bu fark büyük ölçüde gürültü olabilir.

## Uygulamada: ekran görüntüsünden sayfa — 2026-11-28 (yeniden eğitim yok)

**Neden:** Model kutuları iyi buluyordu, ama oluşan sayfa orijinaline benzemiyordu: her buton mavi "Button", her yazı "Text", arka plan kağıt rengi.

**Eklenenler (hepsi cihazda, model değişmedi):**
- Apple'ın hazır OCR'ı (`VNRecognizeTextRequest`, tr + en) gerçek yazıları okuyor. Her satır, içinde kaldığı en küçük yazı/buton/metin kutusu/üst bar elemanına gidiyor; hiçbirine düşmeyen satır yeni yazı elemanı oluyor. Model bu sayede kaçırdığı yazıları da geri kazanıyor.
- Yazı boyutu, okunan satırın yüksekliğinden seçiliyor (kutunun değil; uzun kutular dev yazı yapıyordu).
- Renkler piksellerden: kenar şeridinin en sık rengi sayfa arka planı, kutu içinin en sık rengi buton dolgusu, ondan en farklı renk yazı rengi. Arka planı olmayan buton "Yalın" stile geçiyor.
- iPhone oranındaki görsellerde en üst %6 (durum çubuğu) atılıyor.
- Eğitimdeki iç içe kutu kuralı uygulamada da var: metin kutusunun ya da butonun içindeki yazı kutusu atılıyor. Yoksa satır içteki yazıya gidiyor, metin kutusunda "Enter text" kalıyordu.
- Kamera taraması kapatıldı (kod duruyor): model kamera fotoğraflarında zayıf.

**Deneme (WhatsApp sohbet listesi, simülatör):** Siyah arka plan, "Sohbetler" başlığı, arama kutusunda "Meta AI'a Sor veya Ara", kişi adları, mesaj önizlemeleri ve saatler gerçek metinleriyle geldi; durum çubuğu gelmedi. Kalanlar: profil fotoğrafları boş görsel kutusu, metin kutusunun rengi beyaz kalıyor, iki satırlık yazılar bazen sıkışık.

**Ölçülmedi:** 10 görsellik önce/sonra karşılaştırması henüz yapılmadı; şu an tek ekranla, gözle değerlendirildi.

## Gözcü ilk deneme (Qwen3-VL-8B + LoRA, Kaggle) — 2026-12-05

**Kurulum:** Kaggle GPU T4, Unsloth 4-bit, LoRA r=16, 2 tur. Eğitim: 40'tan az öğesi olan 200 ders ekranı. Ölçüm: aynı koşuldaki 10 ara sınav ekranı. Bir tahmin, türü aynıysa ve IoU >= 0.5 ise doğru sayıldı (`gozcu_metric.py`). Süre ~1,5 saat GPU.

| | precision | recall | f1 |
|---|---|---|---|
| Eğitimden önce | 0.092 | 0.085 | 0.088 |
| Eğitimden sonra | 0.864 | 0.834 | **0.848** |

- Okunamayan cevap: 0. Model her seferinde geçerli bir JSON listesi yazdı.
- Sonuç: model işi öğreniyor, yöntem doğru.
- Dikkat: Ölçüm sadece 10 ekranla yapıldı ve ekranlar kolaydı (40'tan az öğe). Kalabalık ekranlarda puan düşük çıkabilir. Asıl ölçüm 149 test ekranında yapılacak.
- Kaggle notu: "Save & Run All" 2 saat sırada bekledi. Editörde canlı "Run All" hemen başladı.

## Mimar ilk deneme (Qwen3-VL-8B + LoRA, Kaggle) — 2026-12-05

**Kurulum:** Gözcü denemesiyle aynı (40'tan az öğeli 200 ders ekranı, 2 tur, 10 ara sınav ekranı). Eğitim 22 dk, son loss 0.278.

| f1 | eşik 0.5 | eşik 0.9 | okunamayan |
|---|---|---|---|
| GİRDİ (dağınık liste aynen) | 0.921 | 0.309 | – |
| Eğitimden önce | 0.527 | 0.103 | 4/10 |
| Eğitimden sonra | 0.949 | 0.259 | 0/10 |
| Kural kodu (`build_mimar.mimar_answer`, GPU'suz) | 0.951 | 0.310 | – |

- Model işi öğrendi: biçim hatası kalmadı, tekrarları atıyor.
- Ama eğitilmiş model, bedava ve anında çalışan kural kodunu geçemedi. Eşik 0.9'da biraz geride bile kaldı.
- Eşik 0.9 bu iş için uygun bir ölçü değil: ±8'lik kaymayı resim görmeden geri almak mümkün değil. Kural kodu bile 0.309'dan 0.310'a çıkabildi.
- Sonuç: Mimar'ı yapay zekâ ajanı yerine kural kodu olarak çalıştırmak aynı sonucu daha ucuza veriyor.

## Usta ilk deneme (Qwen3-VL-8B + LoRA, Kaggle) — 2026-12-06

**Kurulum:** 40'tan az öğeli 50 ders ekranı, 1 tur (13 adım, 0,26 saat), 5 ara sınav ekranı. Loss 0.765 → 0.756.

| | elements | properties | background | okunamayan |
|---|---|---|---|---|
| Eğitimden önce | 0.0 | 1.0* | 0.0 | 0/5 |
| Eğitimden sonra | 0.0 | 1.0* | 0.0 | 0/5 |

\* Eşleşen öğe olmayınca puan kodu 1.0 veriyor; gerçek başarı değil.

- Model girdiyi kopyaladı: `frame` olarak 0-1000 listesini (`[298, 59, 706, 455]`) yazdı, beklenen `{"x":0.298,...}` değildi; `properties` yazmadı; `background` yerine uydurma bir görsel nesnesi yazdı.
- Sebep: eğitim çok kısa ve model koordinat dönüştürmek zorunda (LLM'ler hesapta zayıf).
- Asıl bulgu: Usta'nın doğru cevabı tamamen kodla üretiliyor (`build_usta.usta_page`: frame = Mimar kutusu / 1000, renkler pikselden, yazı stili yükseklikten, yazı Gözcü'den). Eğitilmiş model en iyi ihtimalle bu kodu taklit eder, geçemez. Mimar'daki durumun aynısı; üstelik her ekran ~2000 token üretmek gerekiyor.
- Sonuç: Usta da kod olarak kalır. Yapay zekâ yalnızca Gözcü. Usta'nın yapay zekâ olması ancak koddan iyi doğru cevaplar (ör. "orijinal ekran + PaperCraft'ta elle yapılmış hali" çiftleri) olursa yeniden düşünülür.

## Gözcü tam eğitim (Qwen3-VL-8B + LoRA, Kaggle) — 2026-12-07

**Kurulum:** Kaggle T4, Unsloth 4-bit, LoRA r=16, 696 ders ekranının hepsi, 2 tur (348 adım, 1 sa 40 dk).
Loss 0.96 → ~0.33 (50. adımdan sonra yatay, 2. tur küçük düşüş). Ölçüm: hiç görülmemiş 149 final (test) ekranı, ~3 saat.

| | precision | recall | f1 |
|---|---|---|---|
| Tümü (149) | 0.705 | 0.684 | **0.679** |
| Kolay (<40 öğe) | 0.704 | 0.688 | 0.682 |
| Kalabalık (≥40 öğe) | 0.724 | 0.561 | 0.580 |

- Okunamayan cevap: 0 / 149.
- Denemedeki 0.848 iyimsermiş: 10 ara sınav ekranıyla ölçülmüştü. Gerçek sayı 0.68.
- "Kalabalık" grubunda sadece 4 ekran var; o satır yorumlanmamalı.

### Hata analizi (`sonuc.json`, öğe bazında: 2.324 doğru öğe, 2.287 tahmin)

| ölçü | f1 |
|---|---|
| tür + IoU ≥ 0.5 (asıl ölçü) | 0.652 |
| tür önemsiz, IoU ≥ 0.5 | 0.721 |
| tür + IoU ≥ 0.3 | 0.696 |
| tür önemsiz, IoU ≥ 0.1 (kaba yer) | ~0.84 |

- Tür karışması ~7 puan: çoğu ikon/görselin `button` denmesi (image→button 40, symbol→button 38). `button` precision 0.47.
- Kutu hassasiyeti ~5 puan (IoU 0.3–0.5 arası).
- Geri kalan ~16 puan öğe hiç eşleşmiyor. En kötü ekranlara bakınca (`data/muianno/gozcu_tam/worst/`) çoğu etiket ayrıntı farkı:
  satırın tamamı tek `button` etiketlenmiş, model içindeki avatarı ve yazıyı ayrı bulmuş (0547);
  başlık + alt yazı iki ayrı `text`, model tek kutu yapmış (0316). Bunlar PaperCraft için hata sayılmaz, ölçü gerçeği olduğundan kötü gösteriyor.
- Gerçek zayıflık küçük ikonlar: `symbol` recall 0.35 (0316'daki ">" okları kaçmış). Yüksekliği ekranın %2,5'inden küçük öğelerin %65'i bulunuyor, büyüklerin %81'i.
  Olası sebep: görseller yarı boyutta (414×896) verildi.
- İyi türler: switch 0.95, textField 0.89, tabBar 0.92, navigationBar 0.82 recall.

## Gözcü 2. tam eğitim (3/4 boyut + kutulu ekranlar 2 kat) — 2026-12-07

**Kurulum:** v1 ile aynı, iki fark: görseller 621×1344 (önce 414×896), kutu (`box`) içeren 263 ekran eğitimde iki kez (959 örnek). Test seti aynı 149 ekran (`build_kaggle.py --scale 0.75`, `kaggle/gozcu_tam_v2.ipynb`). Eğitim ~3 sa 17 dk, sınav 6,2 sa.

| | precision | recall | f1 |
|---|---|---|---|
| Tümü (149) v1 → v2 | 0.705 → 0.708 | 0.684 → 0.702 | 0.679 → **0.693** |
| Kolay (<40 öğe) | 0.708 | 0.705 | 0.695 |
| Kalabalık (≥40 öğe, 4 ekran) | 0.709 | 0.613 | 0.641 |

Tür bazında recall / precision (v1 → v2):

| tür | n | recall | precision |
|---|---|---|---|
| text | 1010 | 0.68 → 0.73 | 0.70 → 0.76 |
| symbol | 350 | 0.35 → 0.41 | 0.62 → 0.70 |
| button | 348 | 0.74 → 0.72 | 0.47 → 0.52 |
| image | 222 | 0.70 → 0.72 | 0.69 → 0.71 |
| switch | 64 | 0.95 → 0.75 | 0.97 → 1.00 |
| box | 56 | 0.43 → 0.46 | 0.63 → **0.31** |
| textField | 45 | 0.89 → 0.82 | 0.87 → 0.79 |

- Okunamayan cevap: 1 / 149.
- Büyük görsel küçük öğelere yaradı: text ve symbol yükseldi.
- Kutulu ekranları tekrarlamak kutuyu çözmedi: recall neredeyse aynı, ama model artık her yere kutu diyor (precision yarıya indi). Kutu için piksel tabanlı kod daha umut verici.
- Switch recall düştü (0.95 → 0.75); sebebi bakılmadı.
- Karar: v2 kullanılacak (`data/muianno/gozcu_tam_v2/gozcu_lora`, git dışı).

## Gözcü Mac'te (MLX) — 2026-12-10

**Kurulum:** Gözcü v2 LoRA'sı `gozcu_to_mlx.py` ile MLX biçimine çevrildi, `mlx-vlm` 0.8.4 ile Apple M2 / 16 GB'ta çalıştırıldı. Aynı 149 test ekranı, aynı prompt, görseller 621×1344, `temperature 0` (`gozcu_mlx.py --every 1`). Temel model iki sıkıştırmayla denendi: Kaggle'da eğitim bitsandbytes 4-bit (NF4) üzerinde yapılmıştı; MLX'in kendi 4-bit ve 8-bit sürümleri kullanıldı.

| 149 ekran | precision | recall | f1 | ekran başı | en yüksek bellek |
|---|---|---|---|---|---|
| Kaggle (v2) | 0.708 | 0.702 | **0.693** | — | — |
| Mac, MLX 8-bit | 0.701 | 0.685 | **0.682** | 68 sn | 10,4 GB |
| Mac, MLX 4-bit | 0.682 | 0.674 | **0.661** | 45 sn | 6,6 GB |

Ekran ekran Kaggle'la kıyas (f1):

| | aynı | Mac daha iyi | Kaggle daha iyi |
|---|---|---|---|
| 8-bit | 95 | 21 | 33 |
| 4-bit | 70 | 31 | 48 |

- Okunamayan cevap: ikisinde de 0 (Kaggle'da 1).
- 8-bit Kaggle'a çok yakın (−0.011); 4-bit belirgin geride (−0.032). Fark sıkıştırmadan: LoRA NF4 üzerinde eğitildi, MLX 4-bit temel modeli farklı sıkıştırıyor, sınırdaki kararlar (ör. açılır pencerenin arkasındaki sayfa, resim mi kutu mu) değişiyor. 8-bit orijinal ağırlıklara daha yakın.
- Kalabalık ekranlarda (4 ekran) Mac biraz daha iyi; örnek az, yorum yapılmamalı.
- Dönüşüm doğrulandı: temel Qwen (eğitimsiz) 0031'de f1 0.00, Gözcü 1.00.
- Sunucu (`mlx_vlm.server` + `gozcu_server_check.py`) doğrudan çalıştırmayla aynı puanı verdi (0031: 1.00, 0811: 0.83).
- Ham çıktılar: `data/muianno/gozcu_mlx/test149_{8bit,4bit}.txt` (git dışı).
- Açık karar: hız mı (4-bit, ~45 sn, 6,6 GB) doğruluk mu (8-bit, ~68 sn, 10,4 GB). Öneri: 8-bit; bir ekranın sayfaya dönüşmesi zaten tek seferlik bir iş.
