//
//  ScreenshotImportTests.swift
//  PaperCraftTests
//

import CoreGraphics
import Testing
@testable import PaperCraft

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

    // MARK: - Öğelerden eleman

    private func assemble(_ items: [GozcuItem]) -> ImportedScreen {
        ScreenshotImporter.assemble(items: items, pixels: nil, imageWidth: 1179, imageHeight: 2556, catalog: catalog)
    }

    @Test func itemBecomesElementWithFrameAndText() {
        let screen = ScreenshotImporter.assemble(items: [GozcuItem(label: "button", box: [100, 500, 900, 560], text: "Devam")],
                                                 pixels: nil, imageWidth: 1179, imageHeight: 2556, catalog: catalog)
        #expect(screen.elements.map(\.type) == [.button])
        #expect(screen.elements[0].frame == NormalizedFrame(x: 0.1, y: 0.5, width: 0.8, height: 0.06))
        #expect(screen.elements[0].properties.text == "Devam")
    }

    @Test func textFieldTextBecomesPlaceholder() {
        let screen = assemble([GozcuItem(label: "textField", box: [100, 300, 900, 350], text: "Search")])
        #expect(screen.elements[0].properties.placeholder == "Search")
    }

    @Test func tabBarWordsBecomeTabs() {
        let screen = assemble([GozcuItem(label: "tabBar", box: [0, 900, 1000, 1000],
                                         text: "Meetings Calling Search Messaging")])
        let items = screen.elements[0].properties.items ?? []
        #expect(items.map(\.text) == ["Meetings", "Calling", "Search", "Messaging"])
        #expect(items.map(\.symbolName) == ["house", "magnifyingglass", "person", "circle"])
    }

    @Test func tabBarKeepsDefaultsWhenWordCountDoesNotFit() {
        let defaults = catalog.makeElement(of: .tabBar)!.properties.items
        for text in [nil, "Home", "A B C D E F"] {
            let screen = assemble([GozcuItem(label: "tabBar", box: [0, 900, 1000, 1000], text: text)])
            #expect(screen.elements[0].properties.items == defaults)
        }
    }

    @Test func unknownLabelsAreDropped() {
        let screen = assemble([GozcuItem(label: "unknown", box: [100, 300, 900, 350], text: nil),
                               GozcuItem(label: "checkbox", box: [100, 400, 900, 450], text: nil)])
        #expect(screen.elements.isEmpty)
    }

    @Test func largestElementComesFirst() {
        let screen = assemble([GozcuItem(label: "text", box: [150, 320, 500, 350], text: "Hi"),
                               GozcuItem(label: "box", box: [100, 300, 900, 600], text: nil)])
        #expect(screen.elements.map(\.type) == [.box, .text])
    }

    @Test func boxesAreClampedAndEmptyOnesDropped() {
        let screen = assemble([GozcuItem(label: "box", box: [-20, 100, 1100, 150], text: nil),
                               GozcuItem(label: "box", box: [500, 500, 500, 600], text: nil)])
        #expect(screen.elements.count == 1)
        #expect(screen.elements[0].frame.x == 0)
        #expect(screen.elements[0].frame.width == 1)
    }

    @Test func paragraphStaysBody() {
        #expect(TextSizer.style(for: String(repeating: "x", count: 100), widthPoints: 350, heightPoints: 63) == .body)
        #expect(TextSizer.style(for: "Welcome", widthPoints: 200, heightPoints: 41) == .largeTitle)
        #expect(TextSizer.style(for: "Sign in", widthPoints: 100, heightPoints: 22) == .body)
        #expect(TextSizer.style(for: "Terms", widthPoints: 60, heightPoints: 10) == .caption)
    }

    @Test func centeredTextIsCentered() {
        let screen = assemble([GozcuItem(label: "text", box: [300, 100, 700, 130], text: "Hello"),
                               GozcuItem(label: "text", box: [40, 200, 400, 230], text: "Hello")])
        let aligns = screen.elements.map(\.properties.textAlignment)
        #expect(aligns.contains(.center))
        #expect(aligns.contains(.leading))
        #expect(screen.elements.first { $0.frame.y < 0.15 }?.properties.textAlignment == .center)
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
        // y 0.01–0.03 = üstteki durum çubuğu
        let items = [GozcuItem(label: "text", box: [100, 10, 200, 30], text: "21:04"),
                     GozcuItem(label: "button", box: [100, 400, 900, 460], text: nil)]
        let screen = ScreenshotImporter.assemble(items: items, pixels: pixels, imageWidth: 390, imageHeight: 844, catalog: catalog)
        #expect(screen.elements.map(\.type) == [.button])
        #expect(screen.background?.color == "#000000")
    }
}
