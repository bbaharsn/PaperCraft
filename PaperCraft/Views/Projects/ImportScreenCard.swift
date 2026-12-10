//
//  ImportScreenCard.swift
//  PaperCraft
//

import ImageIO
import PhotosUI
import SwiftUI

/// Sayfalar ızgarasında "Yeni sayfa"nın yanındaki kart: bir ekran görüntüsündeki elemanları,
/// yazıları ve renkleri bulup yeni bir sayfa ekler.
/// Kamerayla tarama (`DocumentScanner`) şimdilik kapalı: model kamera fotoğraflarında zayıf.
struct ImportScreenCard: View {
    let project: Project
    /// Yeni sayfanın editörde açılması istenince çağrılır.
    let onOpen: (ScreenRecord) -> Void

    @State private var isPickingPhoto = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var isAnalysing = false
    /// Doluysa uyarı açık; içindeki yazı uyarının başlığı.
    @State private var alertMessage: String?

    var body: some View {
        Button { isPickingPhoto = true } label: {
            card
        }
        .buttonStyle(.plain)
        .disabled(isAnalysing)
        .accessibilityLabel("Görselden sayfa ekle")
        .photosPicker(isPresented: $isPickingPhoto, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await importPhoto(item) }
        }
        .alert(alertMessage ?? "", isPresented: isShowingAlert) {
            Button("Tekrar dene") { isPickingPhoto = true }
            Button("Vazgeç", role: .cancel) {}
        }
    }

    // MARK: - Görünüm

    /// `ProjectPagesView`'daki "Yeni sayfa" kartıyla aynı ölçü ve biçim.
    private var card: some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                .strokeBorder(Theme.ink.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                .aspectRatio(project.device.canvasSize.width / project.device.canvasSize.height, contentMode: .fit)
                .overlay {
                    if isAnalysing {
                        VStack(spacing: 10) {
                            ProgressView()
                            Text("Analiz ediliyor…")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Theme.ink.opacity(0.7))
                        }
                    } else {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 32, weight: .medium))
                            .foregroundStyle(Theme.ink.opacity(0.6))
                    }
                }
                .contentShape(Rectangle())
            Text("Görselden sayfa")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ink.opacity(0.7))
                .padding(.horizontal, 2)
        }
    }

    // MARK: - Analiz

    private func importPhoto(_ item: PhotosPickerItem) async {
        isAnalysing = true
        defer {
            isAnalysing = false
            pickerItem = nil   // aynı fotoğraf tekrar seçilebilsin
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let device = project.device
            // Veri yalnızca bu görevde yaşar; tam boy görsel hiç açılmaz, küçük hali okunur
            let screen = try await Task.detached(priority: .userInitiated) {
                guard let image = Self.smallImage(from: data) else { throw CocoaError(.fileReadCorruptFile) }
                let catalog = try ComponentCatalog.load().sized(for: device)
                // Geçici: Task 5 adresi ayara bağlar
                let client = GozcuClient(address: "127.0.0.1:8080")!
                return try await ScreenshotImporter.screen(from: image, client: client, catalog: catalog)
            }.value
            finish(with: screen)
        } catch {
            alertMessage = "Görsel analiz edilemedi"
        }
    }

    /// Eleman bulunamadıysa boş sayfa eklenmez, uyarı açılır.
    private func finish(with screen: ImportedScreen) {
        guard !screen.elements.isEmpty else {
            alertMessage = "Bu görselde eleman bulunamadı"
            return
        }
        onOpen(project.addScreen(elements: screen.elements, background: screen.background))
    }

    /// Fotoğrafı en uzun kenarı 2048 px olacak şekilde, yönünü düzelterek açar. İstemci bunu
    /// sunucuya göndermeden önce kendisi küçültür; küçük yazılar kaybolmasın diye bu boyut.
    nonisolated private static func smallImage(from data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2048
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private var isShowingAlert: Binding<Bool> {
        Binding(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } })
    }
}
