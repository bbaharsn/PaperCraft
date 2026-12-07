//
//  TextSizer.swift
//  PaperCraft
//

import Foundation

/// Görselden okunan yazıya, satırının yüksekliğine uyan yazı stilini seçer.
nonisolated enum TextSizer {

    /// Sıkı bir yazı kutusunda harf boyu, satır yüksekliğinin yaklaşık bu kadarı.
    static let glyphRatio = 0.85

    /// Bir satırın yüksekliğine (point) sığan en büyük stil; hiçbiri sığmazsa en küçüğü.
    /// Küçük olana yuvarlanır: yazı kutusundan taşmasın, "…" ile kesilmesin.
    static func style(forLineHeight points: Double) -> TextFontStyle {
        let glyph = points * glyphRatio
        let styles: [TextFontStyle] = [.largeTitle, .title, .body, .caption]   // büyükten küçüğe
        return styles.first { Double($0.pointSize) <= glyph } ?? .caption
    }
}
