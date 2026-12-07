# LLM boru hattı — Aşama 2: Veri hazırlama (kısa tasarım)

## Amaç
Eski YOLO yöntemi bırakılıyor. Ekran görüntüsü → PaperCraft sayfası işini 3 adım yapacak
(Gözcü → Mimar → Usta). Gözcü tek açık kaynak model (Qwen3-VL-8B) + 1 LoRA eki, bulut sunucuda.
Mimar (`ml/mimar.py`) ve Usta (`ml/build_usta.py`, `usta_page`) kod; aşağıdaki kararlara bak.
Bu doküman yalnızca Gözcü'nün verisini kapsar.

## Veri
- MUIAnno iOS-1K: 1000 iOS ekranı (828×1792), 27.799 insan kontrollü etiket.
- Lisans CC BY-NC 4.0. PaperCraft kişisel proje, bu yüzden kullanılabilir; atıf zorunlu.
- Kaynak klasöre dokunulmaz; çıktı `ml/data/muianno/` (git'e girmez).

## Tür eşlemesi (kullanıcı onayladı)
| PaperCraft | Kaynak türler |
|---|---|
| text | Label, Plain Text, Text, Clickable Text |
| button | Button, Floating Action Button |
| textField | Text Field, Search Bar |
| image | Image, Logo, Illustration, Avatar, Map View, Gallery |
| symbol | Icon |
| box | Card, rect, Banner, Dialog, Bottom Sheet |
| switch | Switch, Toggle |
| slider | Slider |
| navigationBar | Top Navigation Bar, Toolbar |
| tabBar | Tab Bar |
| (atılır) | Tab — sekme barının parçası |
| unknown | geri kalan her şey |

Tür adları büyük/küçük harfe duyarsız eşlenir (`Clickable text` = `Clickable Text`).

## Çıktı biçimi (ekran başına bir JSON)
```json
{ "screen_id": "0001", "width": 828, "height": 1792,
  "elements": [ { "type": "button", "bbox": [0.045, 0.706, 0.95, 0.759],
                  "text": "Continue with Google", "clickable": true } ] }
```
- `bbox` = [sol, üst, sağ, alt], 0–1 arası, görsel sınırına kırpılmış.
- Alanı sıfır olan kutular atılır.
- Qwen'in beklediği ölçeğe (0–1000) çevirme eğitim verisi üretilirken yapılır.

## Kontrol
30 ekran için kutuların görselin üstüne çizildiği kontrol görselleri (`ml/data/muianno/check/`).

## Karar: Mimar yapay zekâ değil, kod (2026-12-05)
Mimar'ın işi (tekrar atma, kenar hizalama, boy eşitleme, barları tam genişlik, sıralama) kurallardan
ibaret ve eğitim cevapları zaten bu kurallarla üretiliyordu. Kaggle denemesinde eğitilmiş model
(kaba f1 0.949) kural kodunu (0.951) geçemedi; ince hizalamada ikisi de girdiyi geçemiyor, çünkü
resim görmeden kaymış bir kutunun gerçek yeri bilinemez (ayrıntı: `ml/results.md`).
Bu yüzden Mimar `ml/mimar.py` olarak kalır: anında, bedava, hep aynı sonucu verir.
Sunucuda Gözcü'nün cevabı bu koddan geçip Usta'ya gider. Usta'nın eğitim girdisi de aynı kodla
üretildiği için eğitim ve kullanım birbirini tutar.

## Karar: Usta da yapay zekâ değil, kod (2026-12-06)
Usta'nın doğru cevabı tamamen kodla üretiliyor: frame Mimar'ın kutusundan, renkler pikselden
(uygulamadaki `ElementColorizer` kuralları), yazı stili satır yüksekliğinden, yazı Gözcü'den.
Eğitilmiş model en iyi ihtimalle bu kodu taklit eder. Kaggle denemesinde (50 ekran, 13 adım) model
girdiyi kopyaladı, puan 0 (ayrıntı: `ml/results.md`). Bu yüzden Usta `build_usta.usta_page` olarak kalır.
Sunucuda akış: Gözcü (GPU) → `mimar.py` → `usta_page` → sayfa JSON'u uygulamaya.
Usta ancak koddan iyi doğru cevaplar olursa (ör. "orijinal ekran + PaperCraft'ta elle yapılmış hali"
çiftleri) yeniden yapay zekâ olarak düşünülür.

## Eğitim verisi
- Bölme: %70/15/15 (696/150/149), seed 42, 10'lu ekran blokları halinde (aynı uygulama iki tarafa düşmesin).
- `ml/data/muianno/train/`: gozcu_{train,val,test}.jsonl, usta_{train,val,test}.jsonl, split.json.
- Boş yazılar Apple Vision ile dolduruldu (`ml/muianno_ocr.json`).
- Puan: Gözcü `ml/gozcu_metric.py`, Usta `ml/usta_metric.py`.
