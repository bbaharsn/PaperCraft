//
//  GozcuClient.swift
//  PaperCraft
//

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Yerel Gözcü sunucusuyla (mlx_vlm.server, OpenAI uyumlu) konuşur.
nonisolated struct GozcuClient {
    /// Eğitimdeki prompt; birebir aynı olmalı.
    static let prompt = "Bu iOS ekranındaki arayüz öğelerini listele. Her öğe için label, bbox_2d (0-1000) ve varsa text ver. JSON dizi olarak cevap ver."
    static let imageWidth = 621
    static let imageHeight = 1344

    let baseURL: URL
    private let session: URLSession

    /// Adres kırpılır; `http://` yoksa eklenir. Geçersizse nil.
    init?(address: String, session: URLSession = .shared) {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let full = trimmed.lowercased().hasPrefix("http://") ? trimmed : "http://" + trimmed
        guard let url = URL(string: full), url.host?.isEmpty == false else { return nil }
        self.baseURL = url
        self.session = session
    }

    func items(in image: CGImage) async throws -> [GozcuItem] {
        let model = try await loadedModel()
        guard let png = Self.pngData(resizing: image) else { throw GozcuError.unreadableAnswer }

        var request = URLRequest(url: baseURL.appendingPathComponent("v1/chat/completions"), timeoutInterval: 180)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "model": model,
            "temperature": 0,
            "max_tokens": 3000,
            "messages": [["role": "user", "content": [
                ["type": "image_url", "image_url": ["url": "data:image/png;base64," + png.base64EncodedString()]],
                ["type": "text", "text": Self.prompt],
            ]]],
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data = try await send(request)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String,
              let items = GozcuAnswer.parse(content) else { throw GozcuError.unreadableAnswer }
        return items
    }

    /// /health: model hazırsa adını verir.
    private func loadedModel() async throws -> String {
        let request = URLRequest(url: baseURL.appendingPathComponent("health"), timeoutInterval: 5)
        let data = try await send(request)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              json["model_ready"] as? Bool == true,
              let model = json["loaded_model"] as? String else { throw GozcuError.notReady }
        return model
    }

    /// İstek gönderir; iptal her zaman CancellationError olur, diğer hatalar unreachable.
    private func send(_ request: URLRequest) async throws -> Data {
        do {
            let (data, response) = try await session.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw GozcuError.unreachable }
            return data
        } catch let error as GozcuError {
            throw error
        } catch {
            if Task.isCancelled || (error as? URLError)?.code == .cancelled || error is CancellationError {
                throw CancellationError()
            }
            throw GozcuError.unreachable
        }
    }

    /// Görseli 621x1344'e çizip PNG yapar; tek kopya budur.
    private static func pngData(resizing image: CGImage) -> Data? {
        guard let context = CGContext(data: nil, width: imageWidth, height: imageHeight, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: imageWidth, height: imageHeight))
        guard let resized = context.makeImage() else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, resized, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
