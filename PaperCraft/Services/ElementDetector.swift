//
//  ElementDetector.swift
//  PaperCraft
//

import CoreML
import Vision

/// Ekran görüntüsündeki arayüz elemanlarını (buton, yazı, görsel…) cihazda bulur.
/// Model `PaperCraftDetector` (YOLO, NMS dahil). Simülatörde CPU'da çalışır.
nonisolated enum ElementDetector {

    /// Model bir kez yüklenir. Yükleme başarısız olursa çökmek yerine `detect` hata fırlatır.
    private static let model: Result<VNCoreMLModel, Error> = Result {
        let configuration = MLModelConfiguration()
        return try VNCoreMLModel(for: PaperCraftDetector(configuration: configuration).model)
    }

    /// Bulunan kutuları, katalogdaki varsayılan özelliklerle canvas elemanlarına çevirir.
    /// Düşük güvenli ve tanınmayan türler atılır; büyük eleman önce gelir (altta çizilsin).
    static func elements(from boxes: [DetectedBox],
                         catalog: ComponentCatalog,
                         minimumConfidence: Double = 0.4) -> [CanvasElement] {
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        let sorted = boxes.sorted { $0.visionBox.width * $0.visionBox.height > $1.visionBox.width * $1.visionBox.height }
        return sorted.compactMap { box in
            guard box.confidence >= minimumConfidence,
                  let type = ElementType(rawValue: box.label), type != .unknown,
                  var element = catalog.makeElement(of: type) else { return nil }
            let rect = box.visionBox.intersection(unit)
            guard !rect.isNull, rect.width > 0, rect.height > 0 else { return nil }
            // Vision'da y alttan başlar, canvas'ta üstten
            element.frame = NormalizedFrame(x: rect.minX, y: 1 - rect.maxY, width: rect.width, height: rect.height)
            return element
        }
    }

    /// En uzun kenarı `maxSide`'ı geçmeyecek şekilde küçültür; zaten küçükse aynısını döner.
    static func downscaled(_ image: CGImage, maxSide: Int = 1024) -> CGImage {
        let longest = max(image.width, image.height)
        guard longest > maxSide else { return image }
        let scale = Double(maxSide) / Double(longest)
        let width = max(1, Int((Double(image.width) * scale).rounded()))
        let height = max(1, Int((Double(image.height) * scale).rounded()))
        guard let context = CGContext(data: nil, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage() ?? image
    }

    /// Görseli küçültüp modele verir; her kutu için en olası etiketi döner.
    static func detect(in image: CGImage) throws -> [DetectedBox] {
        let model = try model.get()
        let request = VNCoreMLRequest(model: model)
        // Görsel tek bir ekran sayılır: kutular tüm görsele göre normalize gelsin
        request.imageCropAndScaleOption = .scaleFill
        let handler = VNImageRequestHandler(cgImage: downscaled(image))
        try handler.perform([request])

        let observations = request.results as? [VNRecognizedObjectObservation] ?? []
        return observations.compactMap { observation in
            guard let top = observation.labels.first else { return nil }
            return DetectedBox(label: top.identifier,
                               confidence: Double(top.confidence),
                               visionBox: observation.boundingBox)
        }
    }
}
