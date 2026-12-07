//
//  TextRecognizer.swift
//  PaperCraft
//

import Vision

/// Görseldeki yazıları cihazda okur (Apple'ın hazır OCR'ı, eğitim gerekmez).
nonisolated enum TextRecognizer {

    /// Türkçe ve İngilizce; cihaz hangisini destekliyorsa o kullanılır.
    private static let preferredLanguages = ["tr-TR", "en-US"]

    static func lines(in image: CGImage) throws -> [RecognizedLine] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let supported = Set((try? request.supportedRecognitionLanguages()) ?? [])
        let languages = preferredLanguages.filter(supported.contains)
        if !languages.isEmpty { request.recognitionLanguages = languages }

        try VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { observation in
            guard let text = observation.topCandidates(1).first?.string
                .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            let box = observation.boundingBox
            // Vision'da y alttan başlar, canvas'ta üstten
            return RecognizedLine(text: text,
                                  frame: NormalizedFrame(x: box.minX, y: 1 - box.maxY,
                                                         width: box.width, height: box.height))
        }
    }
}
