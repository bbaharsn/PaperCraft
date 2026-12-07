# Ekran görüntüsünden sayfa: orijinaline benzetme — Tasarım

**Tarih:** 2026-11-28
**Durum:** Onay bekliyor
**Önceki iş:** `2026-11-25-ui-detector-design.md` (model `vins-2` uygulamada)

## Amaç ve neden

Model ekran görüntüsündeki elemanların yerini iyi buluyor. Ama oluşan sayfa orijinaline benzemiyor: her buton mavi ve üstünde "Button" yazıyor, her yazı "Text", arka plan hep varsayılan renk. Bahar gerçek görsellerle denedi ve sonucu "çizim yapmıyor" diye yorumladı.

Bu adımın hedefi, ekran görüntüsünden oluşan sayfanın **orijinaline benzemesi**. Bunu **yeniden eğitim olmadan** yapacağız: modelin bulduğu kutuların içini gerçek yazı ve renkle dolduracağız.

Kamera fotoğrafı bu adımın kapsamında değil. Model kamerada zayıf; bunun için önce veri gerekiyor (bkz. Sonraki adım).

## Hedefler

1. "Kamerayla tara" kullanıcıya gösterilmez. Kart doğrudan fotoğraf seçiciyi açar. Tarama kodu silinmez.
2. **Yazı:** Elemanların içindeki gerçek metin okunur ve elemana yazılır. Modelin kaçırdığı yazılar da ayrı yazı elemanı olarak eklenir.
3. **Renk:** Sayfanın arka plan rengi, butonların dolgu ve yazı rengi, yazıların rengi görselden alınır.
4. **Durum çubuğu:** Ekranın en üstündeki saat, sinyal ve pil alanında bulunan elemanlar atılır.
5. **Ölçüm:** 10 gerçek ekran görüntüsünde önce/sonra görselleri ve kısa yorum `ml/results.md`'ye yazılır.

## Hedef olmayanlar

- Yeniden eğitim, yeni sınıflar (checkbox, slider): ScreenParse adımı.
- Kamera fotoğrafı kalitesi.
- Yazı tipi ve yazı boyutunu birebir tutturmak. Yazı boyutu kutu yüksekliğinden kabaca seçilebilir, ama zorunlu değil.
- Görseldeki fotoğrafları (avatar vb.) kırpıp `image` elemanına koymak. Güzel bir fikir, ayrı bir iş olarak not edildi.

## Kısıtlar

- Hepsi cihazda, internetsiz çalışır. Görsel dışarı gönderilmez.
- Görsel en uzun kenarı 1024 px olacak şekilde küçültülmüş olarak işlenir ([[memory-safe-code]]). OCR bu boyutta yeterince doğru değilse OCR için en fazla 2048 px kullanılabilir; bu karar uygulayıcıya bırakıldı ama ölçümle gerekçelendirilmeli.
- iOS 17.6 ve macOS'ta derlenmeli.
- Analiz süresi gözle fark edilir şekilde uzamamalı (hedef: iPhone'da toplam 2 saniyenin altında).

## Kararlaştırılan tasarım

### Akış

```
görsel → küçült → model (kutular) ┐
                 → OCR (satırlar) ├→ birleştir → durum çubuğunu at → renkleri ölç → CanvasElement'ler + sayfa arka planı
```

### 1. Kamera

`ImportScreenCard` menüsü kaldırılır; karta dokununca doğrudan `PhotosPicker` açılır. `DocumentScanner` ve `ScannedPage` kodda kalır (ileride kamera geri gelecek).

### 2. Yazı (OCR)

- `VNRecognizeTextRequest`, `recognitionLevel = .accurate`, diller `["tr-TR", "en-US"]`.
- Her OCR satırı, merkezi hangi `text`, `button`, `textField` ya da `navigationBar` kutusunun içindeyse ona atanır. Birden fazla kutuya düşerse en küçük kutu kazanır.
- Bir kutuya düşen satırlar yukarıdan aşağıya birleştirilir (satır arası boşlukla).
  - `text`, `button` → `text`
  - `textField` → `placeholder`
  - `navigationBar` → başlık alanı
- Hiçbir kutuya düşmeyen satırlar yeni bir `text` elemanı olur.
- Hiç satır düşmeyen kutular katalogdaki varsayılan metniyle kalır.

### 3. Renk

- **Sayfa arka planı:** Görselin kenar şeridindeki piksellerin en sık rengi (renkler kabaca gruplanarak sayılır). `ScreenBackground` düz renk olarak atanır.
- **Buton:** Kutunun içindeki en sık renk `fillColor`. O renkten en farklı olan sık renk `contentColor`.
- **Yazı:** Kutunun içinde arka plandan en farklı olan sık renk `contentColor`.
- Diğer elemanların rengi değişmez.

### 4. Durum çubuğu

Tamamı görselin en üst %6'sında kalan elemanlar ve OCR satırları atılır. %6, iPhone durum çubuğunun yüksekliği kadar (yaklaşık 50/844 pt).

### 5. Kod yerleşimi

Mevcut kalıp korunur: ağır iş `ElementDetector` gibi `nonisolated` servislerde, saf birleştirme ve renk hesapları birim testli saf fonksiyonlarda. Her tür kendi dosyasında.

### 6. Test

- Saf fonksiyonlar birim testli olur: satır atama, birleştirme, durum çubuğu filtresi, baskın renk ve zıt renk.
- OCR için bir duman testi: üstünde bilinen bir yazı çizilmiş görselde o yazı okunuyor mu?
- Simülatörde: WhatsApp ve Hava Durumu ekran görüntüleriyle önce/sonra karşılaştırması.

## Uygulayıcıya bırakılanlar

- Renk gruplama yöntemi (ör. kanal başına 4 bit'e indirip sayma).
- OCR çözünürlüğü (1024 ya da 2048, ölçüme göre).
- Yazı boyutunu kutu yüksekliğinden seçip seçmemek.

## Sonraki adım (bu tasarımın dışında)

ScreenParse (CC-BY-4.0, 1,4M web ekran görüntüsü) ile checkbox ve slider sınıflarını ekleyip yeniden eğitim. Kamera ise kendi etiketli fotoğraflarımızla ele alınacak.
