//
//  TextMerger.swift
//  PaperCraft
//

import Foundation

/// Okunan yazı satırlarını modelin bulduğu elemanlara dağıtır.
nonisolated enum TextMerger {

    /// Yazı taşıyabilen türler.
    static let textTypes: Set<ElementType> = [.text, .button, .textField, .navigationBar]

    /// Her satır, merkezi içinde kalan en küçük yazı taşıyan elemana gider; aynı elemana düşen satırlar
    /// yukarıdan aşağıya birleştirilir. Hiçbir elemana düşmeyen satır yeni bir yazı elemanı olur (en üstte).
    /// Yazı elemanlarının boyutu, kutunun değil okunan satırların yüksekliğinden seçilir.
    static func merge(_ lines: [RecognizedLine], into elements: [CanvasElement],
                      catalog: ComponentCatalog) -> [CanvasElement] {
        var assigned: [Int: [RecognizedLine]] = [:]
        var leftovers: [RecognizedLine] = []

        for line in lines {
            let center = (x: line.frame.x + line.frame.width / 2, y: line.frame.y + line.frame.height / 2)
            let owner = elements.indices
                .filter { textTypes.contains(elements[$0].type) && contains(elements[$0].frame, center) }
                .min { area(elements[$0].frame) < area(elements[$1].frame) }
            if let owner { assigned[owner, default: []].append(line) } else { leftovers.append(line) }
        }

        let canvasHeight = catalog.referenceCanvas.height
        var result = elements
        for (index, owned) in assigned {
            let text = owned.sorted { ($0.frame.y, $0.frame.x) < ($1.frame.y, $1.frame.x) }
                .map(\.text).joined(separator: "\n")
            if result[index].type == .textField {
                result[index].properties.placeholder = text
            } else {
                result[index].properties.text = text
            }
            if result[index].type == .text {
                let tallest = owned.map(\.frame.height).max() ?? 0
                result[index].properties.textStyle = TextSizer.style(forLineHeight: tallest * canvasHeight)
            }
        }
        for line in leftovers {
            guard var element = catalog.makeElement(of: .text) else { continue }
            element.frame = line.frame
            element.properties.text = line.text
            element.properties.textStyle = TextSizer.style(forLineHeight: line.frame.height * canvasHeight)
            result.append(element)
        }
        return result
    }

    private static func contains(_ frame: NormalizedFrame, _ point: (x: Double, y: Double)) -> Bool {
        point.x >= frame.x && point.x <= frame.x + frame.width
            && point.y >= frame.y && point.y <= frame.y + frame.height
    }

    private static func area(_ frame: NormalizedFrame) -> Double { frame.width * frame.height }
}
