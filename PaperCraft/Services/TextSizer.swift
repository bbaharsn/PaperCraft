//
//  TextSizer.swift
//  PaperCraft
//

import Foundation

/// Yazıya, kutusuna sığan en büyük stili seçer. `ml/build_usta.py` içindeki `text_style` ile birebir aynı kural.
nonisolated enum TextSizer {

    /// Büyükten küçüğe stiller.
    private static let styles: [TextFontStyle] = [.largeTitle, .title, .body, .caption]

    /// Satır sayısı harf sayısından tahmin edilir (ortalama harf genişliği, punto'nun yarısı);
    /// satırlar kutu yüksekliğine sığan ilk stil seçilir. Hiçbiri sığmazsa `.caption`.
    static func style(for text: String, widthPoints: Double, heightPoints: Double) -> TextFontStyle {
        for style in styles {
            let size = Double(style.pointSize)
            let lines = max(1, (Double(text.count) * 0.5 * size / max(widthPoints, 1)).rounded(.up))
            if lines * size * 1.2 <= heightPoints * 1.05 { return style }
        }
        return .caption
    }
}
