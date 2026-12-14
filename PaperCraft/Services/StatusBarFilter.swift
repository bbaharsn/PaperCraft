//
//  StatusBarFilter.swift
//  PaperCraft
//

import Foundation

/// Telefon ekran görüntüsünün en üstündeki saat, sinyal ve pil alanını yok sayar.
nonisolated enum StatusBarFilter {

    /// iPhone durum çubuğu yaklaşık 50 / 844 pt.
    static let height = 0.06
    /// Sadece telefon oranındaki (dik ve uzun) görsellerde uygulanır; iPad'de çubuk çok daha ince.
    static let minimumAspect = 1.6

    /// Görsel telefon oranındaysa, tamamı durum çubuğu şeridinde kalan çerçeveleri atar.
    static func keeps(_ frame: NormalizedFrame, imageWidth: Int, imageHeight: Int) -> Bool {
        guard imageWidth > 0, Double(imageHeight) / Double(imageWidth) >= minimumAspect else { return true }
        return frame.y + frame.height > height
    }
}
