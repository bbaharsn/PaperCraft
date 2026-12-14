# Görselden sayfa: uygulamayı Gözcü sunucusuna bağlamak

Tarih: 2026-12-10 · Dal: `feature/ui-detector`

## Amaç ve neden

"Görselden sayfa" kartı ekran görüntüsündeki elemanları bugün eski YOLO modeliyle (`ElementDetector`) buluyor. Bunun yerine Bahar'ın kendi eğittiği Gözcü (Qwen3-VL-8B + LoRA) kullanılacak. Gözcü Mac'te MLX ile çalışıyor (8-bit temel model, 149 test ekranında f1 0.682, ekran başına ~68 sn; ayrıntı: `ml/results.md`). Yön kararı 2026-12-05'te verildi: YOLO yolu bırakılıyor.

## Hedefler

- Kart fotoğrafı Gözcü sunucusuna gönderir, gelen öğe listesini sayfaya çevirir.
- Hem simülatörde hem de aynı Wi-Fi'deki gerçek iPhone'da çalışır (Bahar iki yerde de deneyecek).
- Bekleme sırasında ilerleme gösterilir ve iptal edilebilir.
- Sunucu kapalıysa ya da cevap bozuksa anlaşılır bir mesaj çıkar.
- Eski YOLO kodu ve modeli uygulamadan kaldırılır.

## Hedef olmayanlar

- Sunucuyu ağda kendiliğinden bulmak (Bonjour); adres elle girilir.
- Bulut sunucu (vLLM): şimdilik yok. Aynı OpenAI biçimini konuştuğu için ileride yalnızca adres değişir.
- Kamera taraması (`DocumentScanner`): kapalı kalır, bu işin dışında.
- Gözcü'nün kutu (`box`) zayıflığını düzeltmek, yeniden eğitmek.
- Cevabı akış hâlinde (streaming) göstermek.

## Kaçınılacaklar (çalışsa bile başarısızlık sayılır)

- Sunucu kapalıyken uygulamanın donması, çökmesi ya da sessizce boş sayfa eklemesi.
- 60 saniyelik standart zaman aşımı yüzünden her uzun ekranın "hata" vermesi.
- Fotoğrafın yerel ağ dışına gitmesi.
- Tam boy görselin bellekte tutulması (bkz. bellek dostu kod kuralı).

## Kısıtlar

- Sunucu, `mlx-vlm`'in hazır sunucusu, değiştirilmeden kullanılır: `POST /v1/chat/completions` ve `GET /health`.
- Gözcü eğitimdeki koşulları ister: görsel **621×1344**, eğitimdeki prompt (`Bu iOS ekranındaki arayüz öğelerini listele. Her öğe için label, bbox_2d (0-1000) ve varsa text ver. JSON dizi olarak cevap ver.`), `temperature 0`, `max_tokens 3000`.
- Gerçek iPhone `localhost`'a ulaşamaz: sunucu `--host 0.0.0.0` ile açılır, uygulama Mac'in ağ adresine bağlanır.
- iOS: düz HTTP ile yerel ağ için `NSAppTransportSecurity > NSAllowsLocalNetworking = YES` ve `NSLocalNetworkUsageDescription` gerekir.
- Proje iOS + macOS; ikisinde de derlenmeli.

## Yaklaşımlar

| | Nasıl | Artı | Eksi |
|---|---|---|---|
| **A — Uygulama çevirir (seçildi)** | Hazır sunucu yalnızca Gözcü'yü çalıştırır; Swift tarafı Mimar → renkler → sayfa | Sunucuya kod yok; renk, durum çubuğu ve iç içe eleman temizliği zaten Swift'te; buluta geçişte yalnızca adres değişir | Mimar hem Python'da (eğitim verisi için) hem Swift'te olur |
| B — Kendi sunucumuz çevirir | Python sunucu: Gözcü → `mimar.py` → Usta → sayfa JSON | Python kodu olduğu gibi kullanılır | Yeni sunucunun bakımı; renk kuralları iki dile bölünür; yeni JSON sözleşmesi; buluta taşınacak bir parça daha |

Bahar A'yı seçti (2026-12-10).

## Akış

```
ImportScreenCard
  └─ fotoğraf (en uzun kenar 2048) ──▶ GozcuClient
        GET  /health                 → loaded_model (sunucu açık mı + hangi model)
        POST /v1/chat/completions    → görsel 621×1344 PNG base64 + prompt
     ◀── cevap metni
  GozcuAnswer.parse        → [GozcuItem] (label, bbox_2d 0–1000, text?)   okunamazsa hata
  Mimar.tidy               → tekrarlar atılır, kenarlar hizalanır, barlar tam genişlik
  GozcuItem → CanvasElement (katalog varsayılanı + frame = bbox/1000 + text)
  StatusBarFilter, NestedElementFilter, ElementColorizer   (bugünkü kod, aynen)
  ──▶ ImportedScreen ──▶ project.addScreen
```

## Kararlar

Bahar'ın kararları:
- Yaklaşım A.
- Gerçek iPhone aynı ağdan bağlanacak.
- Temel model 8-bit.

Benim kararlarım (düzeltilebilir):
- **Adres ayarı:** `@AppStorage("gozcuAddress")`, varsayılan `127.0.0.1:8080`. Kartta küçük bir "Gözcü adresi" düğmesi, metin alanlı bir uyarı açar. Yalnızca `host:port` yazılır, başına `http://` eklenir.
- **Model adı:** İstekteki `model` alanı `/health`'teki `loaded_model`'den alınır. Sabit yazılırsa ve sunucuda farklı bir model yüklüyse sunucu ikinci bir modeli yüklemeye çalışır; 16 GB'ta bellek taşar.
- **Zaman aşımı:** istek başına 180 sn, `/health` için 5 sn.
- **Yazılar:** Gözcü'nün `text` alanı kullanılır, OCR (`TextRecognizer` + `TextMerger`) bu akıştan çıkar. `textField`'ta yazı placeholder olur. `text` elemanının stili kutu yüksekliğinden `TextSizer` ile seçilir.
- **Etiketler:** Gözcü etiketleri `ElementType` adlarıyla aynıdır. `unknown` ve tanınmayanlar atılır. Büyük eleman önce gelir, altta çizilsin diye (bugünkü kural).
- **Mimar Swift'e birebir taşınır:** aynı kurallar, tolerans 10 / 1000. Python testleri Swift testlerine çevrilir, iki taraf aynı sonucu versin.
- **Kaldırılacaklar:** `ElementDetector`, `DetectedBox`, `PaperCraftDetector.mlpackage`, `ElementDetectorTests`, Lisanslar ekranındaki YOLO / Ultralytics kaydı. OCR yalnızca bu akışta kullanılıyorsa `TextRecognizer`, `TextMerger`, `RecognizedLine` ve testleri de kalkar. Böylece YOLO'nun AGPL lisans sorusu da kapanır.
- **Mesajlar:**
  - "Gözcü'ye ulaşılamadı. Mac'te sunucu açık mı? (adres)"
  - "Gözcü'nün cevabı okunamadı"
  - "Bu görselde eleman bulunamadı" (bugünkü mesaj)
  - İptal edilirse mesaj çıkmaz.
- **İlerleme:** `ProgressView` + "Gözcü bakıyor… yaklaşık 1 dakika" + "İptal" düğmesi (görevi iptal eder).
- **Sunucu komutu:** `ml/README.md`'deki komut `--host 0.0.0.0` olur. Ağdaki herkes erişebilir; ev ağı için kabul edilebilir, README'de not düşülür.

## Uygulayıcıya kalanlar

- Dosya adları ve yerleri (her tür kendi dosyasında: `GozcuClient`, `GozcuItem`, `GozcuAnswer`, `Mimar`…).
- `NSAllowsLocalNetworking` bir sözlük olduğu için `INFOPLIST_KEY_` ile yazılamaz. Ya küçük bir `Info.plist` dosyası birleştirilir ya da başka bir yol bulunur.
- Testler: cevap ayrıştırma, Mimar, öğe → eleman çevirisi; istemci için `URLProtocol` taklidiyle istek biçimi, zaman aşımı ve kapalı sunucu.
- Simülatörde ve gerçek iPhone'da elle deneme; sunucu `ml/README.md`'deki komutla açılır.
