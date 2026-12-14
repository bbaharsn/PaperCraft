//
//  ElementColorizer.swift
//  PaperCraft
//

import Foundation

/// Elemana görseldeki kendi bölgesinin renklerini verir.
nonisolated enum ElementColorizer {

    /// Butonun rengi sayfanınkine bu kadar yakınsa arka planı yok sayılır (yalın buton).
    static let plainButtonDistance = 30.0

    static func colorize(_ element: inout CanvasElement, pixels: ImagePixels, pageColor: PixelColor?) {
        guard let dominant = pixels.dominantColor(in: element.frame) else { return }
        switch element.type {
        case .button:
            if let pageColor, dominant.distance(to: pageColor) < plainButtonDistance {
                // Arka planı olmayan buton: yalın stilde ana renk yazının rengidir
                element.properties.fill = .plain
                if let text = pixels.contrastingColor(in: element.frame, against: dominant) {
                    element.properties.fillColor = text.hexString
                }
            } else {
                element.properties.fill = .filled
                element.properties.fillColor = dominant.hexString
                if let text = pixels.contrastingColor(in: element.frame, against: dominant) {
                    element.properties.contentColor = text.hexString
                }
            }
        case .text:
            if let text = pixels.contrastingColor(in: element.frame, against: dominant) {
                element.properties.contentColor = text.hexString
            }
        default:
            break
        }
    }
}
