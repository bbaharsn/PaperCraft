//
//  ScreenshotImporter.swift
//  PaperCraft
//

import CoreGraphics

/// Ekran görüntüsünden sayfa çıkarır: model elemanları bulur, OCR yazıları okur,
/// pikseller renkleri verir. Ağır iş; ana iş parçacığının dışında çağrılır.
nonisolated enum ScreenshotImporter {

    static func screen(from image: CGImage, catalog: ComponentCatalog) throws -> ImportedScreen {
        let boxes = try ElementDetector.detect(in: image)
        let lines = (try? TextRecognizer.lines(in: image)) ?? []   // OCR olmazsa elemanlar yine gelsin
        return assemble(boxes: boxes, lines: lines, pixels: ImagePixels(image),
                        imageWidth: image.width, imageHeight: image.height, catalog: catalog)
    }

    /// Saf birleştirme: test edilebilsin diye model ve OCR'dan ayrı.
    static func assemble(boxes: [DetectedBox], lines: [RecognizedLine], pixels: ImagePixels?,
                         imageWidth: Int, imageHeight: Int, catalog: ComponentCatalog) -> ImportedScreen {
        func keeps(_ frame: NormalizedFrame) -> Bool {
            StatusBarFilter.keeps(frame, imageWidth: imageWidth, imageHeight: imageHeight)
        }
        let detected = NestedElementFilter.removingNested(
            ElementDetector.elements(from: boxes, catalog: catalog).filter { keeps($0.frame) })
        var elements = TextMerger.merge(lines.filter { keeps($0.frame) }, into: detected, catalog: catalog)

        guard let pixels else { return ImportedScreen(elements: elements, background: nil) }
        let pageColor = pixels.edgeColor()
        for index in elements.indices {
            ElementColorizer.colorize(&elements[index], pixels: pixels, pageColor: pageColor)
        }
        let background = pageColor.map { ScreenBackground(color: $0.hexString) }
        return ImportedScreen(elements: elements, background: background)
    }
}
