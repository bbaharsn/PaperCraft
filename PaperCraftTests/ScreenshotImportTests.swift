//
//  ScreenshotImportTests.swift
//  PaperCraftTests
//

import CoreGraphics
import Testing
@testable import PaperCraft
#if os(iOS)
import UIKit
#endif

@MainActor
struct ScreenshotImportTests {

    let catalog: ComponentCatalog

    init() throws {
        catalog = try ComponentCatalog.load()
    }

    // MARK: - Yardımcılar

    private func element(_ type: ElementType, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CanvasElement {
        var element = catalog.makeElement(of: type)!
        element.frame = NormalizedFrame(x: x, y: y, width: w, height: h)
        return element
    }

    private func line(_ text: String, _ x: Double, _ y: Double, _ w: Double = 0.1, _ h: Double = 0.02) -> RecognizedLine {
        RecognizedLine(text: text, frame: NormalizedFrame(x: x, y: y, width: w, height: h))
    }

    /// Tek renk zemin üstüne dikdörtgenler çizer; `rects` canvas gibi sol üstten, 0...1.
    private func image(width: Int, height: Int, background: (Int, Int, Int),
                       rects: [(NormalizedFrame, (Int, Int, Int))] = []) -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        func fill(_ c: (Int, Int, Int), _ r: CGRect) {
            context.setFillColor(red: CGFloat(c.0) / 255, green: CGFloat(c.1) / 255, blue: CGFloat(c.2) / 255, alpha: 1)
            context.fill(r)
        }
        fill(background, CGRect(x: 0, y: 0, width: width, height: height))
        for (frame, color) in rects {
            let w = Double(width), h = Double(height)
            // CGContext'te y alttan başlar
            fill(color, CGRect(x: frame.x * w, y: (1 - frame.y - frame.height) * h,
                               width: frame.width * w, height: frame.height * h))
        }
        return context.makeImage()!
    }

    // MARK: - Yazı birleştirme

    @Test func lineGoesIntoTheButtonItSitsIn() {
        let button = element(.button, 0.1, 0.5, 0.8, 0.06)
        let merged = TextMerger.merge([line("Giriş yap", 0.4, 0.52)], into: [button], catalog: catalog)
        #expect(merged.count == 1)
        #expect(merged[0].properties.text == "Giriş yap")
    }

    @Test func textFieldGetsThePlaceholder() {
        let field = element(.textField, 0.1, 0.3, 0.8, 0.05)
        let merged = TextMerger.merge([line("E-posta", 0.15, 0.315)], into: [field], catalog: catalog)
        #expect(merged[0].properties.placeholder == "E-posta")
    }

    @Test func linesInOneElementAreJoinedTopToBottom() {
        let text = element(.text, 0.1, 0.1, 0.8, 0.1)
        let merged = TextMerger.merge([line("ikinci", 0.2, 0.15), line("birinci", 0.2, 0.11)],
                                      into: [text], catalog: catalog)
        #expect(merged[0].properties.text == "birinci\nikinci")
    }

    @Test func smallestContainingElementWins() {
        let navigationBar = element(.navigationBar, 0, 0, 1, 0.12)
        let button = element(.button, 0.8, 0.05, 0.15, 0.05)
        let merged = TextMerger.merge([line("Düzenle", 0.82, 0.065)], into: [navigationBar, button], catalog: catalog)
        #expect(merged[1].properties.text == "Düzenle")
        #expect(merged[0].properties.text != "Düzenle")
    }

    @Test func lineOutsideEveryElementBecomesNewText() {
        let image = element(.image, 0.1, 0.1, 0.3, 0.2)
        let merged = TextMerger.merge([line("Merhaba", 0.5, 0.7, 0.2, 0.03)], into: [image], catalog: catalog)
        #expect(merged.count == 2)
        #expect(merged[1].type == .text)
        #expect(merged[1].properties.text == "Merhaba")
        #expect(merged[1].frame == NormalizedFrame(x: 0.5, y: 0.7, width: 0.2, height: 0.03))
    }

    @Test func elementWithoutLinesKeepsCatalogText() {
        let button = element(.button, 0.1, 0.5, 0.8, 0.06)
        let merged = TextMerger.merge([], into: [button], catalog: catalog)
        #expect(merged[0].properties.text == catalog.makeElement(of: .button)!.properties.text)
    }

    // MARK: - Yazı boyutu

    @Test func styleFollowsLineHeight() {
        #expect(TextSizer.style(forLineHeight: 41) == .largeTitle)   // 34 pt başlık
        #expect(TextSizer.style(forLineHeight: 21) == .body)         // 17 pt gövde
        #expect(TextSizer.style(forLineHeight: 18) == .caption)      // 15 pt: gövde taşardı
        #expect(TextSizer.style(forLineHeight: 5) == .caption)
    }

    @Test func textSizeComesFromTheLineNotTheBox() {
        // Kutu çok uzun ama içindeki satır gövde boyutunda: dev yazı çıkmamalı
        let tall = element(.text, 0.1, 0.1, 0.6, 120.0 / 852)
        let merged = TextMerger.merge([line("Fotoğraf", 0.15, 0.15, 0.2, 21.0 / 852)], into: [tall], catalog: catalog)
        #expect(merged[0].properties.textStyle == .body)
    }

    @Test func newTextFromLeftoverLineIsSized() {
        let merged = TextMerger.merge([line("Sohbetler", 0.1, 0.1, 0.5, 41.0 / 852)], into: [], catalog: catalog)
        #expect(merged[0].properties.textStyle == .largeTitle)
    }

    // MARK: - İç içe kutular

    @Test func textInsideTextFieldIsDroppedSoTheFieldGetsTheLine() {
        let field = element(.textField, 0.05, 0.3, 0.9, 0.05)
        let inner = element(.text, 0.15, 0.31, 0.5, 0.03)
        let image = element(.image, 0.1, 0.6, 0.3, 0.2)
        let kept = NestedElementFilter.removingNested([field, inner, image])
        #expect(kept.map(\.type) == [.textField, .image])
    }

    @Test func textOnlyTouchingAButtonIsKept() {
        let button = element(.button, 0.1, 0.5, 0.3, 0.05)
        let text = element(.text, 0.35, 0.5, 0.3, 0.05)   // yarısı dışarıda
        #expect(NestedElementFilter.removingNested([button, text]).count == 2)
    }

    // MARK: - Durum çubuğu

    @Test func statusBarStripIsDroppedOnPhoneShots() {
        let clock = NormalizedFrame(x: 0.1, y: 0.01, width: 0.1, height: 0.03)
        let title = NormalizedFrame(x: 0.1, y: 0.08, width: 0.5, height: 0.05)
        #expect(!StatusBarFilter.keeps(clock, imageWidth: 1170, imageHeight: 2532))
        #expect(StatusBarFilter.keeps(title, imageWidth: 1170, imageHeight: 2532))
    }

    @Test func statusBarFilterSkipsNonPhoneShapes() {
        let top = NormalizedFrame(x: 0.1, y: 0.01, width: 0.1, height: 0.03)
        #expect(StatusBarFilter.keeps(top, imageWidth: 1640, imageHeight: 2360))   // iPad oranı
    }

    // MARK: - Renk

    @Test func dominantAndContrastingColors() throws {
        let frame = NormalizedFrame(x: 0.2, y: 0.4, width: 0.6, height: 0.2)
        let inner = NormalizedFrame(x: 0.4, y: 0.47, width: 0.2, height: 0.06)   // "yazı"
        let pixels = try #require(ImagePixels(image(width: 200, height: 400, background: (255, 255, 255),
                                                    rects: [(frame, (0, 122, 255)), (inner, (255, 255, 255))])))
        let dominant = try #require(pixels.dominantColor(in: frame))
        #expect(dominant.distance(to: PixelColor(red: 0, green: 122, blue: 255)) < 10)
        let text = try #require(pixels.contrastingColor(in: frame, against: dominant))
        #expect(text.distance(to: PixelColor(red: 255, green: 255, blue: 255)) < 10)
    }

    @Test func noContrastingColorInAFlatArea() throws {
        let pixels = try #require(ImagePixels(image(width: 100, height: 100, background: (40, 40, 40))))
        let frame = NormalizedFrame(x: 0, y: 0, width: 1, height: 1)
        #expect(pixels.contrastingColor(in: frame, against: PixelColor(red: 40, green: 40, blue: 40)) == nil)
    }

    @Test func edgeColorIsThePageBackground() throws {
        let card = NormalizedFrame(x: 0.1, y: 0.2, width: 0.8, height: 0.6)
        let pixels = try #require(ImagePixels(image(width: 200, height: 400, background: (17, 17, 17),
                                                    rects: [(card, (240, 240, 240))])))
        #expect(pixels.edgeColor()?.hexString == "#111111")
    }

    @Test func hexStringFormat() {
        #expect(PixelColor(red: 172, green: 81, blue: 53).hexString == "#AC5135")
    }

    @Test func filledButtonGetsItsColors() throws {
        let frame = NormalizedFrame(x: 0.1, y: 0.4, width: 0.8, height: 0.1)
        let label = NormalizedFrame(x: 0.4, y: 0.43, width: 0.2, height: 0.04)
        let pixels = try #require(ImagePixels(image(width: 200, height: 400, background: (255, 255, 255),
                                                    rects: [(frame, (52, 199, 89)), (label, (0, 0, 0))])))
        var button = element(.button, frame.x, frame.y, frame.width, frame.height)
        ElementColorizer.colorize(&button, pixels: pixels, pageColor: PixelColor(red: 255, green: 255, blue: 255))
        #expect(button.properties.fill == .filled)
        #expect(button.properties.fillColor == "#34C759")
        #expect(button.properties.contentColor == "#000000")
    }

    @Test func buttonWithoutBackgroundBecomesPlain() throws {
        let frame = NormalizedFrame(x: 0.1, y: 0.4, width: 0.8, height: 0.1)
        let label = NormalizedFrame(x: 0.3, y: 0.42, width: 0.4, height: 0.06)
        let pixels = try #require(ImagePixels(image(width: 200, height: 400, background: (255, 255, 255),
                                                    rects: [(label, (255, 59, 48))])))
        var button = element(.button, frame.x, frame.y, frame.width, frame.height)
        ElementColorizer.colorize(&button, pixels: pixels, pageColor: PixelColor(red: 255, green: 255, blue: 255))
        #expect(button.properties.fill == .plain)
        #expect(button.properties.fillColor == "#FF3B30")
    }

    // MARK: - Hepsi bir arada

    @Test func assembleDropsStatusBarAndSetsBackground() throws {
        let pixels = try #require(ImagePixels(image(width: 390, height: 844, background: (0, 0, 0))))
        // Vision kutusu alttan: y 0.97–0.99 = üstteki durum çubuğu
        let boxes = [DetectedBox(label: "text", confidence: 0.9, visionBox: CGRect(x: 0.1, y: 0.97, width: 0.1, height: 0.02)),
                     DetectedBox(label: "button", confidence: 0.9, visionBox: CGRect(x: 0.1, y: 0.4, width: 0.8, height: 0.06))]
        let screen = ScreenshotImporter.assemble(boxes: boxes, lines: [line("21:04", 0.1, 0.01, 0.1, 0.02)],
                                                 pixels: pixels, imageWidth: 390, imageHeight: 844, catalog: catalog)
        #expect(screen.elements.map(\.type) == [.button])
        #expect(screen.background?.color == "#000000")
    }

    #if os(iOS)
    @Test func recognizerReadsDrawnText() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let rendered = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 200), format: format).image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: 600, height: 200))
            ("Hello World" as NSString).draw(at: CGPoint(x: 40, y: 70),
                                             withAttributes: [.font: UIFont.systemFont(ofSize: 48),
                                                              .foregroundColor: UIColor.black])
        }
        let lines = try TextRecognizer.lines(in: try #require(rendered.cgImage))
        #expect(lines.contains { $0.text.localizedCaseInsensitiveContains("hello") })
    }
    #endif
}
