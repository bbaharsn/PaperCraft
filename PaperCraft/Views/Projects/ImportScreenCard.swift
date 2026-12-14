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
    /// Çalışan analiz; İptal bunu iptal eder.
    @State private var analysis: Task<Void, Never>?
    @AppStorage("gozcuAddress") private var gozcuAddress = "127.0.0.1:8080"
    @State private var isEditingAddress = false
    @State private var addressDraft = ""
    /// Doluysa uyarı açık; içindeki yazı uyarının başlığı.
    @State private var alertMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { isPickingPhoto = true } label: {
                card
            }
            .buttonStyle(.plain)
            .disabled(isAnalysing)
            .accessibilityLabel("Görselden sayfa ekle")
            if isAnalysing {
                Button("İptal") { analysis?.cancel() }
                    .font(.system(size: 13, weight: .medium))
            } else {
                Button("Gözcü adresi") {
                    addressDraft = gozcuAddress
                    isEditingAddress = true
                }
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink.opacity(0.5))
                .buttonStyle(.plain)
                .padding(.horizontal, 2)
            }
        }
        .alert("Gözcü adresi", isPresented: $isEditingAddress) {
            TextField("127.0.0.1:8080", text: $addressDraft)
                .autocorrectionDisabled()
            Button("Kaydet") {
                let trimmed = addressDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { gozcuAddress = trimmed }
            }
            Button("Vazgeç", role: .cancel) {}
        }
        .photosPicker(isPresented: $isPickingPhoto, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            analysis = Task { await importPhoto(item) }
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
                            Text("Gözcü bakıyor… yaklaşık 1 dakika")
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 8)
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
            analysis = nil
            pickerItem = nil   // aynı fotoğraf tekrar seçilebilsin
        }
        do {
            // Geçersiz adres fotoğraf yüklenmeden hemen düşsün
            guard let client = GozcuClient(address: gozcuAddress) else { throw GozcuError.unreachable }
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let (image, catalog) = try await Self.prepare(data: data, device: project.device)
            // Bu Task içinde beklenir; İptal doğrudan istemciye ulaşır
            let screen = try await ScreenshotImporter.screen(from: image, client: client, catalog: catalog)
            try Task.checkCancellation()
            finish(with: screen)
        } catch is CancellationError {
            // İptalde mesaj yok
        } catch let error as GozcuError {
            switch error {
            case .unreachable: alertMessage = "Gözcü'ye ulaşılamadı. Mac'te sunucu açık mı? (\(gozcuAddress))"
            case .notReady: alertMessage = "Gözcü hâlâ açılıyor, biraz sonra tekrar dene."
            case .unreadableAnswer: alertMessage = "Gözcü'nün cevabı okunamadı"
            }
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

    /// Küçük görseli açar ve kataloğu yükler; ağır olduğu için arka planda çalışır.
    @concurrent
    nonisolated private static func prepare(data: Data, device: DeviceKind) async throws -> (CGImage, ComponentCatalog) {
        guard let image = smallImage(from: data) else { throw CocoaError(.fileReadCorruptFile) }
        return (image, try ComponentCatalog.load().sized(for: device))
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
