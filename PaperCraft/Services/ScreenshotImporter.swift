//
//  ScreenshotImporter.swift
//  PaperCraft
//

import CoreGraphics

/// Ekran görüntüsünden sayfa çıkarır: Gözcü öğeleri bulur ve yazıları okur, Mimar toparlar,
/// pikseller renkleri verir. Ağır iş; `@concurrent` olduğu için ana iş parçacığının dışında çalışır.
nonisolated enum ScreenshotImporter {

    @concurrent
    static func screen(from image: CGImage, client: GozcuClient, catalog: ComponentCatalog) async throws -> ImportedScreen {
        let items = Mimar.tidy(try await client.items(in: image))
        return assemble(items: items, pixels: ImagePixels(image),
                        imageWidth: image.width, imageHeight: image.height, catalog: catalog)
    }

    /// Saf birleştirme: test edilebilsin diye sunucudan ayrı.
    static func assemble(items: [GozcuItem], pixels: ImagePixels?,
                         imageWidth: Int, imageHeight: Int, catalog: ComponentCatalog) -> ImportedScreen {
        var built: [CanvasElement] = []
        for item in items {
            guard item.box.count == 4,
                  let type = ElementType(rawValue: item.label), type != .unknown,
                  var element = catalog.makeElement(of: type) else { continue }
            let left = clamp(item.box[0]), top = clamp(item.box[1])
            let right = clamp(item.box[2]), bottom = clamp(item.box[3])
            guard right > left, bottom > top else { continue }
            element.frame = NormalizedFrame(x: Double(left) / 1000, y: Double(top) / 1000,
                                            width: Double(right - left) / 1000, height: Double(bottom - top) / 1000)
            let text = item.text
            switch type {
            case .textField:
                if let text { element.properties.placeholder = text }
            case .button, .navigationBar:
                if let text { element.properties.text = text }
            case .tabBar:
                if let tabs = tabs(from: text, defaults: element.properties.items ?? []) {
                    element.properties.items = tabs
                }
            case .text:
                let content = text ?? ""
                element.properties.text = content
                element.properties.textStyle = TextSizer.style(
                    for: content,
                    widthPoints: element.frame.width * catalog.referenceCanvas.width,
                    heightPoints: element.frame.height * catalog.referenceCanvas.height)
                let centered = abs(item.box[0] + item.box[2] - 1000) < 60 && item.box[0] > 60
                element.properties.textAlignment = centered ? .center : .leading
            default:
                break
            }
            built.append(element)
        }
        built.sort { $0.frame.width * $0.frame.height > $1.frame.width * $1.frame.height }   // büyük altta çizilsin

        var elements = NestedElementFilter.removingNested(built.filter {
            StatusBarFilter.keeps($0.frame, imageWidth: imageWidth, imageHeight: imageHeight)
        })

        guard let pixels else { return ImportedScreen(elements: elements, background: nil) }
        let pageColor = pixels.edgeColor()
        for index in elements.indices {
            ElementColorizer.colorize(&elements[index], pixels: pixels, pageColor: pageColor)
        }
        let background = pageColor.map { ScreenBackground(color: $0.hexString) }
        return ImportedScreen(elements: elements, background: background)
    }

    /// Gözcü sekme yazılarını boşlukla birleşik tek metin olarak verir ("Home Search Profile").
    /// Her kelime bir sekme olur; ikonlar sıradaki varsayılandan, yetmezse `circle`.
    /// Kelime sayısı izin verilen sekme sayısına uymazsa `nil`: varsayılan sekmeler kalır.
    private static func tabs(from text: String?, defaults: [TabItem]) -> [TabItem]? {
        let words = (text ?? "").split(whereSeparator: \.isWhitespace).map(String.init)
        guard TabItem.allowedCount.contains(words.count) else { return nil }
        return words.enumerated().map { index, word in
            TabItem(text: word, symbolName: index < defaults.count ? defaults[index].symbolName : "circle")
        }
    }

    private static func clamp(_ value: Int) -> Int { min(max(value, 0), 1000) }
}
