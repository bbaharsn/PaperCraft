// Boş yazıları Apple Vision ile okur (macOS'ta hazır, internete gitmez).
//
// Kullanım:
//     swift ocr_missing.swift <ocr_jobs.json> <muianno_ocr.json>
//
// Her iş için görselden kutuyu (biraz pay bırakarak) keser, Vision'a okutur.
// Çıktı: {"0001": {"7": "Sign in"}}. Okunamayan kutular yazılmaz.
import CoreGraphics
import Foundation
import ImageIO
import Vision

struct Job: Decodable {
    let screen: String
    let id: String
    let image: String
    let bbox: [Double]   // x, y, w, h (piksel)
}

func loadImage(_ path: String) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
}

func read(_ image: CGImage) -> String? {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    try? VNImageRequestHandler(cgImage: image).perform([request])
    let lines = (request.results ?? [])
        .sorted { $0.boundingBox.maxY > $1.boundingBox.maxY }   // Vision'da y aşağıdan yukarı
        .compactMap { $0.topCandidates(1).first }
        .filter { $0.confidence >= 0.3 }
        .map(\.string)
    let text = lines.joined(separator: " ").trimmingCharacters(in: .whitespaces)
    return text.isEmpty ? nil : text
}

let args = CommandLine.arguments
let jobs = try JSONDecoder().decode([Job].self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
var result: [String: [String: String]] = [:]
var cache: (path: String, image: CGImage)?

for (n, job) in jobs.enumerated() {
    if cache?.path != job.image {
        guard let image = loadImage(job.image) else { continue }
        cache = (job.image, image)   // aynı ekranın işleri art arda; tek görsel bellekte
    }
    let image = cache!.image
    let pad = 4.0
    let rect = CGRect(x: job.bbox[0] - pad, y: job.bbox[1] - pad,
                      width: job.bbox[2] + pad * 2, height: job.bbox[3] + pad * 2)
        .intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
    if let crop = image.cropping(to: rect.integral), let text = read(crop) {
        result[job.screen, default: [:]][job.id] = text
    }
    if n % 500 == 0 { print("\(n)/\(jobs.count)") }
}

let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
try encoder.encode(result).write(to: URL(fileURLWithPath: args[2]))
print("\(result.values.reduce(0) { $0 + $1.count }) yazı okundu -> \(args[2])")
