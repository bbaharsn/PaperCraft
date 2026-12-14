//
//  PixelColor.swift
//  PaperCraft
//

import Foundation

/// Görselden ölçülen bir renk (0...255).
nonisolated struct PixelColor: Equatable {
    var red: Int
    var green: Int
    var blue: Int

    /// JSON'da saklanan biçim: "#RRGGBB".
    var hexString: String { String(format: "#%02X%02X%02X", red, green, blue) }

    /// İki renk arasındaki fark (RGB uzayında düz uzaklık; 0 aynı renk, ~441 siyah-beyaz).
    func distance(to other: PixelColor) -> Double {
        let dr = Double(red - other.red), dg = Double(green - other.green), db = Double(blue - other.blue)
        return (dr * dr + dg * dg + db * db).squareRoot()
    }
}
