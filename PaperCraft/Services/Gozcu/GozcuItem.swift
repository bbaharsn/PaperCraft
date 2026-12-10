//
//  GozcuItem.swift
//  PaperCraft
//

/// Gözcü'nün bulduğu tek bir arayüz öğesi.
nonisolated struct GozcuItem: Equatable {
    var label: String
    /// sol, üst, sağ, alt; 0-1000 ölçeğinde
    var box: [Int]
    var text: String?
}
