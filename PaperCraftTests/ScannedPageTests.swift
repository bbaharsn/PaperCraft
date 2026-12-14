//
//  ScannedPageTests.swift
//  PaperCraftTests
//

#if os(iOS)
import UIKit
import Testing
@testable import PaperCraft

struct ScannedPageTests {

    private func makeImage(width: Int, height: Int) -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    @Test func rotatedPageComesOutUpright() throws {
        // Kamera pikselleri yatay saklar, "90° çevir" notu ekler
        let page = UIImage(cgImage: makeImage(width: 400, height: 200), scale: 1, orientation: .right)
        let image = try #require(ScannedPage.uprightImage(page))
        #expect(image.width == 200)
        #expect(image.height == 400)
    }

    @Test func largePageIsDownscaledToMaxSide() throws {
        let page = UIImage(cgImage: makeImage(width: 1500, height: 3000), scale: 1, orientation: .up)
        let image = try #require(ScannedPage.uprightImage(page))
        #expect(image.width == 512)
        #expect(image.height == 1024)
    }

    @Test func smallPageKeepsItsSize() throws {
        let page = UIImage(cgImage: makeImage(width: 300, height: 600), scale: 1, orientation: .up)
        let image = try #require(ScannedPage.uprightImage(page))
        #expect(image.width == 300)
        #expect(image.height == 600)
    }
}
#endif
