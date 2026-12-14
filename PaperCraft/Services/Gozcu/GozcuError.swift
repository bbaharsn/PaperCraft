//
//  GozcuError.swift
//  PaperCraft
//

/// Gözcü sunucusuyla konuşurken olabilecek hatalar.
nonisolated enum GozcuError: Error, Equatable {
    /// Sunucuya ulaşılamadı ya da beklenmeyen HTTP cevabı geldi.
    case unreachable
    /// Sunucu açık ama model henüz yüklenmedi.
    case notReady
    /// Cevap geldi ama okunamadı.
    case unreadableAnswer
}
