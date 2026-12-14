//
//  ImportedScreen.swift
//  PaperCraft
//

import Foundation

/// Bir ekran görüntüsünden çıkarılan sayfa içeriği.
nonisolated struct ImportedScreen {
    var elements: [CanvasElement]
    /// Görselin arka plan rengi; ölçülemediyse `nil` (kağıt rengi kalır).
    var background: ScreenBackground?
}
