//
//  ImagePixels.swift
//  PaperCraft
//

import CoreGraphics

/// Görselin küçük bir kopyasındaki pikseller; bölgelerin baskın renklerini ölçmek için.
nonisolated struct ImagePixels {

    let width: Int
    let height: Int
    /// RGBA, satır satır, üst satır önce.
    private let bytes: [UInt8]

    /// Görseli en uzun kenarı `maxSide` olacak şekilde çizer (renk ölçmek için bu kadarı yeter).
    init?(_ image: CGImage, maxSide: Int = 512) {
        let scale = min(1, Double(maxSide) / Double(max(image.width, image.height)))
        let width = max(1, Int((Double(image.width) * scale).rounded()))
        let height = max(1, Int((Double(image.height) * scale).rounded()))
        self.width = width
        self.height = height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        bytes = buffer
    }

    /// Bölgedeki renkler, en sıktan aza. Yakın renkler kanal başına 16 basamağa gruplanır;
    /// her grubun gerçek ortalaması döner.
    func colors(in frame: NormalizedFrame) -> [(color: PixelColor, share: Double)] {
        colors(inPixels: pixelRect(frame))
    }

    /// En sık renk.
    func dominantColor(in frame: NormalizedFrame) -> PixelColor? {
        colors(in: frame).first?.color
    }

    /// Bölgede `background`'dan en farklı olan, az da olsa belirgin (en az %3) renk: yazının rengi.
    /// Yeterince farklı bir renk yoksa `nil`.
    func contrastingColor(in frame: NormalizedFrame, against background: PixelColor,
                          minimumDistance: Double = 60) -> PixelColor? {
        var best: PixelColor?
        var bestDistance = minimumDistance
        for entry in colors(in: frame) where entry.share >= 0.03 {
            let distance = entry.color.distance(to: background)
            if distance >= bestDistance {
                best = entry.color
                bestDistance = distance
            }
        }
        return best
    }

    /// Sol, sağ ve alt kenar şeridinin en sık rengi: sayfanın arka planı. (Üst kenarda durum çubuğu olur.)
    func edgeColor(strip: Double = 0.03) -> PixelColor? {
        let side = min(width / 2, max(1, Int(Double(width) * strip)))
        let bottom = min(height, max(1, Int(Double(height) * strip)))
        var counts: [Int: (count: Int, red: Int, green: Int, blue: Int)] = [:]
        accumulate(x: 0..<side, y: 0..<height, into: &counts)
        accumulate(x: (width - side)..<width, y: 0..<height, into: &counts)
        accumulate(x: side..<(width - side), y: (height - bottom)..<height, into: &counts)
        return Self.sorted(counts).first?.color
    }

    // MARK: - İç işler

    private func pixelRect(_ frame: NormalizedFrame) -> (x: Range<Int>, y: Range<Int>) {
        let minX = min(width - 1, max(0, Int(frame.x * Double(width))))
        let minY = min(height - 1, max(0, Int(frame.y * Double(height))))
        let maxX = min(width, max(minX + 1, Int(((frame.x + frame.width) * Double(width)).rounded(.up))))
        let maxY = min(height, max(minY + 1, Int(((frame.y + frame.height) * Double(height)).rounded(.up))))
        return (minX..<maxX, minY..<maxY)
    }

    private func colors(inPixels rect: (x: Range<Int>, y: Range<Int>)) -> [(color: PixelColor, share: Double)] {
        var counts: [Int: (count: Int, red: Int, green: Int, blue: Int)] = [:]
        accumulate(x: rect.x, y: rect.y, into: &counts)
        return Self.sorted(counts)
    }

    private func accumulate(x: Range<Int>, y: Range<Int>,
                            into counts: inout [Int: (count: Int, red: Int, green: Int, blue: Int)]) {
        guard !x.isEmpty, !y.isEmpty else { return }
        for row in y {
            for column in x {
                let i = (row * width + column) * 4
                let r = Int(bytes[i]), g = Int(bytes[i + 1]), b = Int(bytes[i + 2])
                let key = (r >> 4) << 8 | (g >> 4) << 4 | (b >> 4)
                let old = counts[key] ?? (0, 0, 0, 0)
                counts[key] = (old.count + 1, old.red + r, old.green + g, old.blue + b)
            }
        }
    }

    private static func sorted(_ counts: [Int: (count: Int, red: Int, green: Int, blue: Int)])
        -> [(color: PixelColor, share: Double)] {
        let total = Double(counts.values.reduce(0) { $0 + $1.count })
        guard total > 0 else { return [] }
        return counts.values
            .sorted { $0.count > $1.count }
            .map { (PixelColor(red: $0.red / $0.count, green: $0.green / $0.count, blue: $0.blue / $0.count),
                    Double($0.count) / total) }
    }
}
