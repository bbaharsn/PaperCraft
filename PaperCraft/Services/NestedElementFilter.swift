//
//  NestedElementFilter.swift
//  PaperCraft
//

import Foundation

/// Bir elemanın parçası olan iç kutuları atar: yazı kutusunun içindeki yazı (placeholder),
/// butonun içindeki yazı ve ikon. Eğitim verisinde de aynı kural uygulanmıştı (`ml/convert_vins.py`).
nonisolated enum NestedElementFilter {

    /// İç kutunun alanının en az bu kadarı dış kutunun içindeyse "içinde" sayılır.
    static let insideRatio = 0.8

    /// iç tür → onu yutan dış türler
    static let swallowedBy: [ElementType: Set<ElementType>] = [
        .text: [.textField, .button],
        .symbol: [.button],
    ]

    static func removingNested(_ elements: [CanvasElement]) -> [CanvasElement] {
        elements.filter { inner in
            guard let outers = swallowedBy[inner.type] else { return true }
            return !elements.contains { outer in
                outers.contains(outer.type) && insideShare(of: inner.frame, in: outer.frame) >= insideRatio
            }
        }
    }

    static func insideShare(of inner: NormalizedFrame, in outer: NormalizedFrame) -> Double {
        let width = min(inner.x + inner.width, outer.x + outer.width) - max(inner.x, outer.x)
        let height = min(inner.y + inner.height, outer.y + outer.height) - max(inner.y, outer.y)
        let area = inner.width * inner.height
        guard width > 0, height > 0, area > 0 else { return 0 }
        return width * height / area
    }
}
