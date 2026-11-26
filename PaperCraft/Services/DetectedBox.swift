//
//  DetectedBox.swift
//  PaperCraft
//

import CoreGraphics

/// Modelin bulduğu tek bir kutu. Koordinatlar Vision'ınkidir: 0...1 arası, orijin sol alt köşe.
nonisolated struct DetectedBox: Equatable {
    let label: String
    let confidence: Double
    let visionBox: CGRect
}
