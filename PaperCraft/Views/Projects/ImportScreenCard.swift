//
//  ImportScreenCard.swift
//  PaperCraft
//

import ImageIO
import PhotosUI
import SwiftUI
#if os(iOS)
import VisionKit
#endif

/// Sayfalar ızgarasında "Yeni sayfa"nın yanındaki kart: bir ekran görüntüsünden ya da
/// kamerayla taranan tasarımdan elemanları bulup yeni bir sayfa ekler.
struct ImportScreenCard: View {
    let project: Project
    /// Yeni sayfanın editörde açılması istenince çağrılır.
    let onOpen: (ScreenRecord) -> Void

    @State private var isPickingPhoto = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var isScanning = false
    /// "Tekrar dene" en son kullanılan kaynağı açar.
    @State private var lastUsedCamera = false
    @State private var isAnalysing = false
    /// Doluysa uyarı açık; içindeki yazı uyarının başlığı.
    @State private var alertMessage: String?

    var body: some View {
        Menu {
            Button("Fotoğraflardan seç", systemImage: "photo.on.rectangle") { pickPhoto() }
            #if os(iOS)
            if VNDocumentCameraViewController.isSupported {
                Button("Kamerayla tara", systemImage: "camera") { scan() }
            }
            #endif
        } label: {
            card
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .disabled(isAnalysing)
        .accessibilityLabel("Görselden sayfa ekle")
        .photosPicker(isPresented: $isPickingPhoto, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await importPhoto(item) }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $isScanning) {
            DocumentScanner(
                onScan: { image in
                    isScanning = false
                    Task { await importScan(image) }
                },
                onCancel: { isScanning = false }
            )
            .ignoresSafeArea()
        }
        #endif
        .alert(alertMessage ?? "", isPresented: isShowingAlert) {
            Button("Tekrar dene") { lastUsedCamera ? scan() : pickPhoto() }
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

    // MARK: - Kaynaklar

    private func pickPhoto() {
        lastUsedCamera = false
        isPickingPhoto = true
    }

    private func scan() {
        lastUsedCamera = true
        isScanning = true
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
            let elements = try await Task.detached(priority: .userInitiated) {
                guard let image = Self.smallImage(from: data) else { throw CocoaError(.fileReadCorruptFile) }
                return try Self.elements(in: image, device: device)
            }.value
            finish(with: elements)
        } catch {
            alertMessage = "Görsel analiz edilemedi"
        }
    }

    private func importScan(_ image: CGImage) async {
        isAnalysing = true
        defer { isAnalysing = false }
        do {
            let device = project.device
            let elements = try await Task.detached(priority: .userInitiated) {
                try Self.elements(in: image, device: device)
            }.value
            finish(with: elements)
        } catch {
            alertMessage = "Görsel analiz edilemedi"
        }
    }

    /// Eleman bulunamadıysa boş sayfa eklenmez, uyarı açılır.
    private func finish(with elements: [CanvasElement]) {
        guard !elements.isEmpty else {
            alertMessage = "Bu görselde eleman bulunamadı"
            return
        }
        onOpen(project.addScreen(elements: elements))
    }

    /// Ağır iş: ana iş parçacığının dışında çağrılır.
    nonisolated private static func elements(in image: CGImage, device: DeviceKind) throws -> [CanvasElement] {
        let catalog = try ComponentCatalog.load().sized(for: device)
        let boxes = try ElementDetector.detect(in: image)
        return ElementDetector.elements(from: boxes, catalog: catalog)
    }

    /// Fotoğrafı en uzun kenarı 1024 px olacak şekilde, yönünü düzelterek açar.
    nonisolated private static func smallImage(from data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1024
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private var isShowingAlert: Binding<Bool> {
        Binding(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } })
    }
}
