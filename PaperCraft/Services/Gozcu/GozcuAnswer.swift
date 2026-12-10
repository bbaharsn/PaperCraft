//
//  GozcuAnswer.swift
//  PaperCraft
//

import Foundation

/// Modelin yazdığı metinden öğe listesini çıkarır (ml/gozcu_metric.py:parse_answer eşi).
nonisolated enum GozcuAnswer {

    /// Okunamazsa nil; okunur ama boşsa [].
    static func parse(_ text: String) -> [GozcuItem]? {
        // İlk "[" ile son "]" arası
        guard let start = text.firstIndex(of: "["),
              let end = text.lastIndex(of: "]"), start < end,
              let data = String(text[start...end]).data(using: .utf8),
              let list = (try? JSONSerialization.jsonObject(with: data)) as? [Any]
        else { return nil }

        return list.compactMap { element in
            guard let dict = element as? [String: Any],
                  let raw = dict["bbox_2d"] as? [Any], raw.count == 4 else { return nil }
            let numbers = raw.compactMap { ($0 as? NSNumber).map { $0.doubleValue } }
            // Güvenilmez çıktı: sonsuz ya da devasa sayı Int'e çevrilirken çökertir
            guard numbers.count == 4, numbers.allSatisfy({ $0.isFinite && abs($0) <= 1e6 }) else { return nil }
            let caption = (dict["text"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            return GozcuItem(label: dict["label"] as? String ?? "",
                             box: numbers.map { Int($0.rounded()) }, text: caption)
        }
    }
}
