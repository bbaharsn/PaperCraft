# Görselden sayfa → Gözcü sunucusu: Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** "Görselden sayfa" kartı elemanları YOLO yerine yerel Gözcü sunucusundan alsın; simülatörde ve aynı Wi-Fi'deki iPhone'da çalışsın.

**Architecture:** Hazır `mlx_vlm.server` yalnızca Gözcü'yü çalıştırır. Swift tarafında dört parça var:
- `GozcuClient` fotoğrafı gönderir.
- `GozcuAnswer` gelen metni `[GozcuItem]`'a çevirir.
- `Mimar` listeyi düzenler.
- `ScreenshotImporter` öğeleri elemana çevirip bugünkü filtrelerden ve renklendiriciden geçirir.

YOLO ve OCR yolu kaldırılır.

**Tech Stack:** Swift 6 / SwiftUI (iOS + macOS), Swift Testing, URLSession, ImageIO.

**Spec:** `docs/superpowers/specs/2026-12-10-gozcu-app-connection-design.md`

## Global Constraints

- Görsel tam olarak **621×1344** piksele gerilir (en-boy korunmaz, eğitimdeki gibi), PNG + base64, `image_url` içinde `data:image/png;base64,...`.
- Prompt birebir: `Bu iOS ekranındaki arayüz öğelerini listele. Her öğe için label, bbox_2d (0-1000) ve varsa text ver. JSON dizi olarak cevap ver.`
- `temperature 0`, `max_tokens 3000`. İstekteki `model`, `GET /health` cevabındaki `loaded_model`'dir; hiçbir yerde sabit model adı yazılmaz.
- Zaman aşımı: `/health` 5 sn, `/v1/chat/completions` 180 sn.
- Adres: `@AppStorage("gozcuAddress")`, varsayılan `127.0.0.1:8080`, kullanıcı `host:port` yazar, uygulama başına `http://` ekler.
- Mesajlar birebir:
  - `Gözcü'ye ulaşılamadı. Mac'te sunucu açık mı? (<adres>)`
  - `Gözcü hâlâ açılıyor, biraz sonra tekrar dene.`
  - `Gözcü'nün cevabı okunamadı`
  - `Bu görselde eleman bulunamadı`
  - İptalde mesaj yok.
- Bekleme metni: `Gözcü bakıyor… yaklaşık 1 dakika`, düğme: `İptal`.
- Her tür kendi dosyasında. Servis türleri `nonisolated`; proje, bugünkü servis türleri gibi varsayılan `MainActor` izolasyonunda.
- Tam boy görsel tutulmaz: kart bugünkü gibi en uzun kenarı 2048 olan küçük kopyayı açar.
- Yeni dosyalar `PaperCraft/` ve `PaperCraftTests/` altına konunca Xcode'a kendiliğinden eklenir (dosya sistemiyle senkron gruplar); `project.pbxproj`'a elle dosya eklenmez.

## Review Focus

1. **Sunucu açık ama model hâlâ yükleniyor** (`/health` → `model_ready: false`): "ulaşılamadı" değil, "hâlâ açılıyor" mesajı beklenir. Test: Task 3 `notReadyWhenModelIsLoading`.
2. **Kullanıcı bekleme sırasında İptal'e basıyor:** İstek iptal olur, mesaj çıkmaz, sayfa eklenmez. Test: Task 3 `cancellationIsNotReportedAsUnreachable`; Task 5'te elle deneme.
3. **Gözcü cevabı yarıda kesilmiş ya da JSON'un etrafında yazı var** (` ```json … ``` `, eksik `]`). Çevrelenmiş JSON okunur; kesik cevap `unreadableAnswer` olur. Test: Task 1 `readsJsonInsideCodeFence`, `truncatedAnswerIsUnreadable`.
4. **Uzun paragraf yazısı:** Çok satırlı bir paragraf `largeTitle` olmamalı, Usta'daki satır tahmini kuralı kullanılır. Test: Task 4 `paragraphStaysBody`.
5. **Kutusu bozuk ya da ekrandan taşan öğe** (`bbox_2d` 3 sayı, sol > sağ, 1000'i aşan değer). Öğe atılır ya da ekrana kırpılır, çökme olmaz. Test: Task 1 `itemsWithoutFourNumbersAreDropped`; Task 4 `boxesAreClampedAndEmptyOnesDropped`.

---

### Task 1: Gözcü cevabını okumak (`GozcuItem`, `GozcuAnswer`)

**Files:**
- Create: `PaperCraft/Services/Gozcu/GozcuItem.swift`
- Create: `PaperCraft/Services/Gozcu/GozcuAnswer.swift`
- Test: `PaperCraftTests/GozcuAnswerTests.swift`

**Interfaces:**
- Produces:
  - `nonisolated struct GozcuItem: Equatable { var label: String; var box: [Int] /* sol, üst, sağ, alt; 0-1000 */; var text: String? }`
  - `nonisolated enum GozcuAnswer { static func parse(_ text: String) -> [GozcuItem]? }`. Okunamazsa `nil` döner; okunur ama boşsa `[]`.

- [ ] **Step 1: Write the failing tests**

```swift
@Test func readsLabelBoxAndText() {
    let items = GozcuAnswer.parse(#"[{"label":"button","bbox_2d":[44,165,952,210],"text":"Giriş"}]"#)
    #expect(items == [GozcuItem(label: "button", box: [44, 165, 952, 210], text: "Giriş")])
}
@Test func readsJsonInsideCodeFence() {
    let items = GozcuAnswer.parse("İşte liste:\n```json\n[{\"label\":\"text\",\"bbox_2d\":[1,2,3,4]}]\n```")
    #expect(items == [GozcuItem(label: "text", box: [1, 2, 3, 4], text: nil)])
}
@Test func truncatedAnswerIsUnreadable() {
    #expect(GozcuAnswer.parse(#"[{"label":"text","bbox_2d":[1,2,3,4]},{"label":"bu"#) == nil)
}
@Test func itemsWithoutFourNumbersAreDropped() {
    let items = GozcuAnswer.parse(#"[{"label":"text","bbox_2d":[1,2,3]},{"label":"image","bbox_2d":[1,2,3,4.6]},"x"]"#)
    #expect(items == [GozcuItem(label: "image", box: [1, 2, 3, 5], text: nil)])
}
@Test func emptyListIsReadable() { #expect(GozcuAnswer.parse("[]") == []) }
```

- [ ] **Step 2: Run, expect FAIL** (tür yok).
  Run: `xcodebuild test -project PaperCraft.xcodeproj -scheme PaperCraft -destination 'platform=iOS Simulator,name=iPhone 16' -only-testing:PaperCraftTests/GozcuAnswerTests 2>&1 | grep -E "error:|\*\* TEST"`

- [ ] **Step 3: Implement.** `ml/gozcu_metric.py:parse_answer`'ın eşi:
  - Metindeki ilk `[` ile son `]` arası `JSONSerialization` ile okunur.
  - Dizi değilse ya da okunamazsa `nil` döner.
  - Her eleman sözlük olmalı, `bbox_2d` 4 sayı olmalı; sayılar `.rounded()` ile `Int`'e çevrilir. `text` boşsa `nil` olur.

- [ ] **Step 4: Run, expect PASS.**

- [ ] **Step 5: Commit** — `Add Gözcü answer parsing`

---

### Task 2: Mimar'ı Swift'e taşımak

**Files:**
- Create: `PaperCraft/Services/Gozcu/Mimar.swift`
- Test: `PaperCraftTests/MimarTests.swift`

**Interfaces:**
- Consumes: `GozcuItem` (Task 1)
- Produces: `nonisolated enum Mimar { static let tolerance = 10; static func tidy(_ items: [GozcuItem]) -> [GozcuItem] }`

- [ ] **Step 1: Write the failing tests.** Bunlar `ml/tests/test_build_mimar.py`'nin birebir eşi; Python ve Swift aynı sonucu vermeli.

```swift
@Test func alignsCloseEdgesAndEqualRowHeights() {
    let out = Mimar.tidy([GozcuItem(label: "button", box: [45, 700, 950, 760], text: "Google"),
                          GozcuItem(label: "button", box: [52, 772, 946, 828], text: "Apple")])
    #expect(out.map(\.box) == [[48, 700, 948, 758], [48, 772, 948, 830]])   // 48.5 → 48: çifte yuvarlama
}
@Test func dropsDuplicatesAndSorts() {
    let out = Mimar.tidy([GozcuItem(label: "text", box: [100, 500, 400, 530], text: "Alt"),
                          GozcuItem(label: "text", box: [100, 100, 400, 130], text: "Üst"),
                          GozcuItem(label: "text", box: [102, 101, 401, 131], text: "Üst")])
    #expect(out.map(\.text) == ["Üst", "Alt"])
}
@Test func barsSpanFullWidth() {
    let out = Mimar.tidy([GozcuItem(label: "tabBar", box: [3, 920, 990, 1000], text: nil),
                          GozcuItem(label: "navigationBar", box: [10, 50, 995, 100], text: nil)])
    #expect(out.map(\.box) == [[0, 50, 1000, 100], [0, 920, 1000, 1000]])
}
```

- [ ] **Step 2: Run, expect FAIL** (`-only-testing:PaperCraftTests/MimarTests`).

- [ ] **Step 3: Implement**, `ml/mimar.py:tidy` ile adım adım aynı:
  1. Tekrarları at: aynı etiket, aynı yazı ve IoU > 0.7.
  2. Barlar (`navigationBar`, `tabBar`) dışındakilerin sol ve sağ kenarlarını `snap` ile hizala; yalnızca yeni sol < yeni sağ ise uygula.
  3. Aynı etiketteki boyları `snap` ile eşitle (alt = üst + yeni boy).
  4. Barları 0–1000 genişliğe yay.
  5. `(üst, sol)` sırasına diz; eşitlikte giriş sırası korunur.

  Tuzak: Python `round` yarımı çifte yuvarlar. Ortalama `(Double(sum) / Double(count)).rounded(.toNearestOrEven)` ile alınır, yoksa ilk test 49 verir. `snap`'te grup, ilk elemandan `tolerance`'tan fazla uzaklaşınca kapanır:

```swift
// sıralı, tekrarsız değerler; grup ilk elemanından tolerance'tan fazla uzaklaşınca kapanır
for v in values.sorted() { if let first = group.first, v - first > tolerance { close(group); group = [] }; group.append(v) }
```

- [ ] **Step 4: Run, expect PASS.**

- [ ] **Step 5: Commit** — `Port Mimar tidy rules to Swift`

---

### Task 3: Sunucuyla konuşmak (`GozcuClient`)

**Files:**
- Create: `PaperCraft/Services/Gozcu/GozcuClient.swift`
- Create: `PaperCraft/Services/Gozcu/GozcuError.swift`
- Test: `PaperCraftTests/GozcuClientTests.swift` (sahte sunucu: `URLProtocol` alt sınıfı, test dosyasının içinde)

**Interfaces:**
- Consumes: `GozcuAnswer.parse`, `GozcuItem` (Task 1)
- Produces:
  - `nonisolated enum GozcuError: Error, Equatable { case unreachable, notReady, unreadableAnswer }`
  - `nonisolated struct GozcuClient`:
    - `static let prompt: String`, `static let imageWidth = 621`, `static let imageHeight = 1344`
    - `let baseURL: URL`
    - `init?(address: String, session: URLSession = .shared)`. Adres kırpılır; `http://` öneki zaten varsa korunur, yoksa eklenir; geçersizse `nil` döner.
    - `func items(in image: CGImage) async throws -> [GozcuItem]`

- [ ] **Step 1: Write the failing tests.** Suite `@Suite(.serialized)`: sahte sunucunun işleyicisi `static` olduğundan testler sırayla çalışır. Her test istekleri kaydeden bir `URLSessionConfiguration.ephemeral` (`protocolClasses = [FakeServer.self]`) kullanır.

```swift
@Test func sendsTrainingPromptImageAndHealthModel() async throws {
    FakeServer.health = #"{"model_ready":true,"loaded_model":"mlx-community/X-8bit"}"#
    FakeServer.answer = #"[{"label":"text","bbox_2d":[1,2,3,4]}]"#
    let items = try await client().items(in: solidImage(width: 1179, height: 2556))
    #expect(items.count == 1)
    let body = try FakeServer.lastChatBody()          // [String: Any]
    #expect(body["model"] as? String == "mlx-community/X-8bit")
    #expect(body["temperature"] as? Double == 0)
    #expect(body["max_tokens"] as? Int == 3000)
    #expect(FakeServer.promptText() == GozcuClient.prompt)
    let png = try #require(FakeServer.imageData())     // data:image/png;base64, sonrası
    let sent = try #require(CGImageSourceCreateWithData(png as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })
    #expect((sent.width, sent.height) == (621, 1344))
    #expect(FakeServer.lastChatRequest?.timeoutInterval == 180)
    #expect(FakeServer.lastHealthRequest?.timeoutInterval == 5)
}
@Test func unreachableWhenHealthFails() async {        // FakeServer URLError(.cannotConnectToHost) verir
    await #expect(throws: GozcuError.unreachable) { try await client().items(in: solidImage()) }
}
@Test func notReadyWhenModelIsLoading() async {        // model_ready:false
    await #expect(throws: GozcuError.notReady) { try await client().items(in: solidImage()) }
}
@Test func garbageAnswerIsUnreadable() async {         // content: "bilmiyorum"
    await #expect(throws: GozcuError.unreadableAnswer) { try await client().items(in: solidImage()) }
}
@Test func cancellationIsNotReportedAsUnreachable() async {  // URLError(.cancelled)
    await #expect(throws: CancellationError.self) { try await client().items(in: solidImage()) }
}
@Test func addressGetsHttpPrefix() {
    #expect(GozcuClient(address: " 192.168.1.24:8080 ")?.baseURL.absoluteString == "http://192.168.1.24:8080")
    #expect(GozcuClient(address: "http://127.0.0.1:8080")?.baseURL.absoluteString == "http://127.0.0.1:8080")
    #expect(GozcuClient(address: "") == nil)
}
```

- [ ] **Step 2: Run, expect FAIL** (`-only-testing:PaperCraftTests/GozcuClientTests`).

- [ ] **Step 3: Implement.**
  1. `GET <base>/health` (5 sn). Ağ hatası → `.unreachable`. `model_ready != true` ya da `loaded_model` yok → `.notReady`.
  2. Görsel `CGContext` ile 621×1344'e çizilir (`interpolationQuality = .high`), `CGImageDestination` ile PNG olur.
  3. `POST <base>/v1/chat/completions` (180 sn), gövde `JSONSerialization` ile:
     ```
     {"model":…, "temperature":0, "max_tokens":3000,
      "messages":[{"role":"user","content":[
        {"type":"image_url","image_url":{"url":"data:image/png;base64,…"}},
        {"type":"text","text":prompt}]}]}
     ```
  4. HTTP 200 dışı → `.unreachable`. `choices[0].message.content` okunamazsa ya da `GozcuAnswer.parse` `nil` dönerse → `.unreadableAnswer`.
  5. `URLError.cancelled` ya da `Task.isCancelled` → `CancellationError`. Bu hiçbir zaman `.unreachable`'a çevrilmez.

- [ ] **Step 4: Run, expect PASS.**

- [ ] **Step 5: Commit** — `Add client for the local Gözcü server`

---

### Task 4: Öğelerden sayfaya + eski YOLO/OCR yolunu kaldırmak

**Files:**
- Modify: `PaperCraft/Services/ScreenshotImporter.swift` (tamamı)
- Modify: `PaperCraft/Services/TextSizer.swift` (satır yüksekliği kuralı yerine Usta kuralı)
- Modify: `PaperCraft/Views/Projects/ImportScreenCard.swift:74-95` (yalnızca çağrı; arayüz Task 5'te)
- Modify: `PaperCraft/Models/License.swift:25-28` (VINS ve Ultralytics kayıtları silinir)
- Modify: `PaperCraftTests/ScreenshotImportTests.swift`
- Delete:
  - `PaperCraft/Services/ElementDetector.swift`, `DetectedBox.swift`, `TextRecognizer.swift`, `TextMerger.swift`, `RecognizedLine.swift`
  - `PaperCraft/Resources/ML/PaperCraftDetector.mlpackage`
  - `PaperCraft/Resources/Licenses/Ultralytics-AGPL.txt`, `VINS-LICENSE.txt`
  - `PaperCraftTests/ElementDetectorTests.swift`

**Interfaces:**
- Consumes: `GozcuClient.items(in:)`, `GozcuError` (Task 3); `Mimar.tidy` (Task 2); bugünkü `StatusBarFilter.keeps`, `NestedElementFilter.removingNested`, `ElementColorizer.colorize`, `ImagePixels`, `catalog.makeElement(of:)`
- Produces:
  - `static func screen(from image: CGImage, client: GozcuClient, catalog: ComponentCatalog) async throws -> ImportedScreen`
  - `static func assemble(items: [GozcuItem], pixels: ImagePixels?, imageWidth: Int, imageHeight: Int, catalog: ComponentCatalog) -> ImportedScreen`
  - `static func style(for text: String, widthPoints: Double, heightPoints: Double) -> TextFontStyle` (`TextSizer`'da)

- [ ] **Step 1: Write the failing tests** (`ScreenshotImportTests`'e).
  - OCR'a bağlı testler silinir: `lineGoesIntoTheButtonItSitsIn` … `textInsideTextFieldIsDroppedSoTheFieldGetsTheLine`, `textOnlyTouchingAButtonIsKept`, `recognizerReadsDrawnText`.
  - `assembleDropsStatusBarAndSetsBackground` yeni imzaya çevrilir.
  - Renk ve durum çubuğu testleri aynen kalır.

```swift
@Test func itemBecomesElementWithFrameAndText() {
    let screen = ScreenshotImporter.assemble(items: [GozcuItem(label: "button", box: [100, 500, 900, 560], text: "Devam")],
                                             pixels: nil, imageWidth: 1179, imageHeight: 2556, catalog: catalog)
    #expect(screen.elements.map(\.type) == [.button])
    #expect(screen.elements[0].frame == NormalizedFrame(x: 0.1, y: 0.5, width: 0.8, height: 0.06))
    #expect(screen.elements[0].properties.text == "Devam")
}
@Test func textFieldTextBecomesPlaceholder()   // label textField, text "Search" → placeholder "Search"
@Test func unknownLabelsAreDropped()            // "unknown", "checkbox" → eleman yok
@Test func largestElementComesFirst()           // box + içindeki text → [.box, .text]
@Test func boxesAreClampedAndEmptyOnesDropped() // [-20,0,1100,50] → x 0, width 1; [500,500,500,600] → atılır
@Test func paragraphStaysBody() {
    #expect(TextSizer.style(for: String(repeating: "x", count: 100), widthPoints: 350, heightPoints: 63) == .body)
    #expect(TextSizer.style(for: "Welcome", widthPoints: 200, heightPoints: 41) == .largeTitle)
    #expect(TextSizer.style(for: "Sign in", widthPoints: 100, heightPoints: 22) == .body)
    #expect(TextSizer.style(for: "Terms", widthPoints: 60, heightPoints: 10) == .caption)
}
@Test func centeredTextIsCentered()             // [300,100,700,130] → .center ; [40,100,400,130] → .leading
```

- [ ] **Step 2: Run, expect FAIL** (`-only-testing:PaperCraftTests/ScreenshotImportTests`).

- [ ] **Step 3: Implement.**
  - **`screen(from:client:catalog:)`:** `client.items(in: image)` → `Mimar.tidy` → `assemble(… pixels: ImagePixels(image) …)`.
  - **`assemble`:**
    - Etiket `ElementType(rawValue:)` ile türe çevrilir; `.unknown` ve tanınmayanlar atılır.
    - frame = kutu / 1000, `0...1`'e kırpılır; genişliği ya da yüksekliği 0 olan atılır.
    - Alana göre büyükten küçüğe sıralanır.
    - Yazı: `textField` → `placeholder`; `text`, `button` ve `navigationBar` → `text`.
    - `text` türünde stil `TextSizer.style(for:widthPoints:heightPoints:)` ile seçilir (kutu × `catalog.referenceCanvas`). Hizalama Usta'daki gibidir: `abs(sol + sağ - 1000) < 60 && sol > 60` → `.center`, değilse `.leading`.
    - Ardından bugünkü sırayla `StatusBarFilter` → `NestedElementFilter` → `ElementColorizer` / arka plan.
  - **`TextSizer.style(for:widthPoints:heightPoints:)`:** `ml/build_usta.py:text_style`'ın birebir eşi. Eski `style(forLineHeight:)` ve `glyphRatio` silinir. Kural, büyükten küçüğe her stil için:
    ```
    satır = max(1, ceil(harf × 0.5 × punto / max(genişlik, 1)))
    satır × punto × 1.2 <= yükseklik × 1.05  ise o stil
    ```
    Hiçbiri sığmazsa `.caption`.
  - **Kart:** Çağrı geçici olarak `GozcuClient(address: "127.0.0.1:8080")!` ile yapılır (Task 5 adresi ayara bağlar). `smallImage` yorumundaki "OCR" ve "1024" ifadeleri düzeltilir.
  - Silinecek dosyalar silinir. `grep -rn "ElementDetector\|TextMerger\|TextRecognizer\|RecognizedLine\|DetectedBox\|PaperCraftDetector" PaperCraft PaperCraftTests` boş dönmeli.

- [ ] **Step 4: Run the full suite + macOS build, expect PASS:**
  `~/.claude/skills/papercraft-verify-and-ship/scripts/verify.sh /Users/baharsen/Documents/PaperCraft <scratchpad>/dd`
  Beklenen: tüm testler geçer, `** BUILD SUCCEEDED **` (macOS ve simülatör).

- [ ] **Step 5: Commit** — `Build imported pages from Gözcü and remove the YOLO and OCR path`

---

### Task 5: Kart arayüzü, adres ayarı, ağ izinleri ve sunucu komutu

**Files:**
- Modify: `PaperCraft/Views/Projects/ImportScreenCard.swift`
- Create: `PaperCraft/Support/Info.plist` (yalnızca ATS sözlüğü). `project.pbxproj` içinde uygulama hedefinin iki yapılandırmasına `INFOPLIST_FILE = PaperCraft/Support/Info.plist` eklenir; `GENERATE_INFOPLIST_FILE = YES` kalır, Xcode ikisini birleştirir. Dosya, uygulama hedefinin kaynak/kopya aşamasına girmemeli: senkron grupta "Build Phases" istisnası ya da klasörü senkron grubun dışına koymak. Uygulayıcı Xcode'un davranışına göre seçer; ölçüt "Multiple commands produce Info.plist" hatası olmamasıdır.
- Modify: `PaperCraft.xcodeproj/project.pbxproj` (`INFOPLIST_KEY_NSLocalNetworkUsageDescription = "Görselden sayfa için Mac'teki Gözcü sunucusuna bağlanılır.";`)
- Modify: `ml/README.md` ("Gözcü sunucusu" bölümü)

**Interfaces:**
- Consumes: `ScreenshotImporter.screen(from:client:catalog:)` (Task 4), `GozcuClient(address:)`, `GozcuError` (Task 3)

- [ ] **Step 1: Implement the card.**
  - `@AppStorage("gozcuAddress") private var gozcuAddress = "127.0.0.1:8080"`.
  - Kartta küçük bir "Gözcü adresi" düğmesi: `TextField`'lı bir `.alert` açar (Kaydet / Vazgeç) ve adresi gösterir.
  - Analiz `@State private var analysis: Task<Void, Never>?` içinde çalışır.
  - Beklerken `ProgressView` + `Gözcü bakıyor… yaklaşık 1 dakika` + `İptal` görünür; İptal `analysis?.cancel()` yapar.
  - Hatalar:
    - `.unreachable` ve geçersiz adres → ulaşılamadı mesajı (adresle birlikte)
    - `.notReady` → hâlâ açılıyor mesajı
    - `.unreadableAnswer` → okunamadı mesajı
    - `CancellationError` → mesaj yok
    - diğerleri → bugünkü `Görsel analiz edilemedi`
  - Metinler Global Constraints'teki gibi.

- [ ] **Step 2: Network permissions.** `Info.plist`:
  ```xml
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
  ```
  Artı yukarıdaki `NSLocalNetworkUsageDescription` anahtarı.

- [ ] **Step 3: README.** Sunucu komutu `--host 0.0.0.0` olur. Yanına not düşülür: "Ev ağındaki her cihaz erişebilir; yalnızca güvendiğin ağda aç. iPhone'da kartın 'Gözcü adresi' düğmesine Mac'in adresini yaz (Sistem Ayarları › Wi-Fi › Ayrıntılar, ör. `192.168.1.24:8080`)."

- [ ] **Step 4: Full suite + builds:** `verify.sh` (Task 4 Step 4'teki komut). Beklenen: tüm testler geçer, iki `** BUILD SUCCEEDED **`.

- [ ] **Step 5: Manual check in the simulator** (papercraft-verify-and-ship skill'indeki simülatör adımları).
  1. Sunucu kapalıyken fotoğraf seç → ulaşılamadı mesajı.
  2. Sunucuyu aç (`ml/README.md`), `ml/` dizininden `0031.png`'yi simülatöre at (`xcrun simctl addmedia booted ~/Desktop/iOS-1K-Mobile-UI-Dataset/images/0031.png`), seç → bekleme metni → sayfa açılır; navigationBar, textField ve tabBar görünür.
  3. Tekrar seç, beklerken İptal → mesaj yok, sayfa eklenmez.

  Ekran görüntüleri alınır. Gerçek iPhone denemesi Bahar'la birlikte yapılır.

- [ ] **Step 6: Commit** — `Connect image import to the Gözcü server with address setting and cancel`
