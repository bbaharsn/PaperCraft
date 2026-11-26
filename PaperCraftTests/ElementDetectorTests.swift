//
//  ElementDetectorTests.swift
//  PaperCraftTests
//

import CoreGraphics
import Testing
@testable import PaperCraft

@MainActor
struct ElementDetectorTests {

    let catalog: ComponentCatalog

    init() throws {
        catalog = try ComponentCatalog.load()
    }

    private func isApprox(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

    private func box(_ label: String, _ rect: CGRect, confidence: Double = 0.9) -> DetectedBox {
        DetectedBox(label: label, confidence: confidence, visionBox: rect)
    }

    private func makeImage(width: Int, height: Int) -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    @Test func flipsYAndKeepsSize() {
        let detected = box("button", CGRect(x: 0.1, y: 0.7, width: 0.5, height: 0.1))
        let e = ElementDetector.elements(from: [detected], catalog: catalog).first!
        #expect(e.type == .button)
        #expect(isApprox(e.frame.x, 0.1) && isApprox(e.frame.y, 0.2)
                && isApprox(e.frame.width, 0.5) && isApprox(e.frame.height, 0.1))
        #expect(e.properties == catalog.makeElement(of: .button)!.properties)
    }

    @Test func dropsLowConfidenceAndUnknownLabels() {
        let rect = CGRect(x: 0.1, y: 0.1, width: 0.2, height: 0.1)
        let boxes = [box("button", rect, confidence: 0.3), box("drawer", rect), box("unknown", rect)]
        #expect(ElementDetector.elements(from: boxes, catalog: catalog).isEmpty)
    }

    @Test func clampsToUnitRange() {
        let detected = box("box", CGRect(x: -0.02, y: 0.5, width: 0.5, height: 0.53))
        let f = ElementDetector.elements(from: [detected], catalog: catalog).first!.frame
        #expect(f.x >= 0 && f.y >= 0)
        #expect(f.x + f.width <= 1 + 1e-9 && f.y + f.height <= 1 + 1e-9)
    }

    @Test func sortsLargestFirst() {
        let boxes = [box("text", CGRect(x: 0.1, y: 0.1, width: 0.1, height: 0.1)),
                     box("box", CGRect(x: 0, y: 0, width: 1, height: 0.5))]
        let types = ElementDetector.elements(from: boxes, catalog: catalog).map(\.type)
        #expect(types == [.box, .text])
    }

    @Test func emptyInputGivesEmptyOutput() {
        #expect(ElementDetector.elements(from: [], catalog: catalog).isEmpty)
    }

    @Test func downscaledLongestSideIs1024() {
        let big = ElementDetector.downscaled(makeImage(width: 4000, height: 3000))
        #expect(big.width == 1024 && big.height == 768)
        let small = ElementDetector.downscaled(makeImage(width: 800, height: 600))
        #expect(small.width == 800 && small.height == 600)
    }

    @Test func detectRunsOnBlankImage() throws {
        _ = try ElementDetector.detect(in: makeImage(width: 400, height: 800))
    }
}
