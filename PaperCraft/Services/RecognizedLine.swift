//
//  RecognizedLine.swift
//  PaperCraft
//

import Foundation

/// Görselde okunan tek bir yazı satırı. Çerçeve canvas gibi sol üstten, 0...1.
nonisolated struct RecognizedLine: Equatable {
    var text: String
    var frame: NormalizedFrame
}
