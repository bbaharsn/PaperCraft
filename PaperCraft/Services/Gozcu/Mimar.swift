//
//  Mimar.swift
//  PaperCraft
//

/// Mimar: Gözcü'nün öğe listesini kurallarla düzene sokar (ml/mimar.py'nin eşi).
nonisolated enum Mimar {
    /// 0-1000 ölçeğinde, ekranın %1'i
    static let tolerance = 10
    private static let bars: Set<String> = ["navigationBar", "tabBar"]

    static func tidy(_ items: [GozcuItem]) -> [GozcuItem] {
        // 1. Tekrarları at: aynı etiket, aynı yazı, IoU > 0.7
        var kept: [GozcuItem] = []
        for e in items where !kept.contains(where: {
            $0.label == e.label && $0.text == e.text && iou($0.box, e.box) > 0.7
        }) {
            kept.append(e)
        }

        // 2. Bar olmayanların sol/sağ kenarlarını hizala
        let bodyIdx = kept.indices.filter { !bars.contains(kept[$0].label) }
        let lefts = snap(bodyIdx.map { kept[$0].box[0] })
        let rights = snap(bodyIdx.map { kept[$0].box[2] })
        for i in bodyIdx {
            let b = kept[i].box
            if let l = lefts[b[0]], let r = rights[b[2]], l < r {
                kept[i].box[0] = l
                kept[i].box[2] = r
            }
        }

        // 3. Aynı türde benzer boyları eşitle
        for label in Set(bodyIdx.map { kept[$0].label }) {
            let same = bodyIdx.filter { kept[$0].label == label }
            let heights = snap(same.map { kept[$0].box[3] - kept[$0].box[1] })
            for i in same {
                let b = kept[i].box
                kept[i].box[3] = b[1] + (heights[b[3] - b[1]] ?? (b[3] - b[1]))
            }
        }

        // 4. Barları tam genişliğe yay
        for i in kept.indices where bars.contains(kept[i].label) {
            kept[i].box[0] = 0
            kept[i].box[2] = 1000
        }

        // 5. (üst, sol) sırası; eşitlikte giriş sırası korunur
        return kept.enumerated().sorted {
            let (a, b) = ($0.element.box, $1.element.box)
            if a[1] != b[1] { return a[1] < b[1] }
            if a[0] != b[0] { return a[0] < b[0] }
            return $0.offset < $1.offset
        }.map(\.element)
    }

    /// Birbirine yakın sayıları ortalamalarına çeker: [eski: yeni]
    private static func snap(_ values: [Int]) -> [Int: Int] {
        var result: [Int: Int] = [:]
        var group: [Int] = []
        func close() {
            // Python round gibi yarımı çifte yuvarlar
            let mean = Int((Double(group.reduce(0, +)) / Double(group.count)).rounded(.toNearestOrEven))
            for g in group { result[g] = mean }
            group = []
        }
        for v in Set(values).sorted() {
            if let first = group.first, v - first > tolerance { close() }
            group.append(v)
        }
        if !group.isEmpty { close() }
        return result
    }

    /// İki kutunun kesişim / birleşim oranı
    private static func iou(_ a: [Int], _ b: [Int]) -> Double {
        let w = min(a[2], b[2]) - max(a[0], b[0])
        let h = min(a[3], b[3]) - max(a[1], b[1])
        if w <= 0 || h <= 0 { return 0 }
        let cut = Double(w * h)
        return cut / (Double((a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1])) - cut)
    }
}
