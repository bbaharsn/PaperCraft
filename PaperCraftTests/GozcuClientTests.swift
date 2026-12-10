//
//  GozcuClientTests.swift
//  PaperCraftTests
//

import Testing
import Foundation
import CoreGraphics
import ImageIO
@testable import PaperCraft

/// Sahte Gözcü sunucusu. Durum `static` olduğundan suite sırayla çalışır.
final class FakeServer: URLProtocol {
    nonisolated(unsafe) static var health = #"{"model_ready":true,"loaded_model":"mlx-community/X-8bit"}"#
    nonisolated(unsafe) static var answer = #"[{"label":"text","bbox_2d":[1,2,3,4]}]"#
    nonisolated(unsafe) static var failure: URLError.Code?
    nonisolated(unsafe) static var lastChatRequest: URLRequest?
    nonisolated(unsafe) static var lastHealthRequest: URLRequest?
    nonisolated(unsafe) static var chatBody: Data?

    static func reset() {
        health = #"{"model_ready":true,"loaded_model":"mlx-community/X-8bit"}"#
        answer = #"[{"label":"text","bbox_2d":[1,2,3,4]}]"#
        failure = nil
        lastChatRequest = nil
        lastHealthRequest = nil
        chatBody = nil
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        if let code = Self.failure {
            client?.urlProtocol(self, didFailWithError: URLError(code))
            return
        }
        let path = request.url?.path ?? ""
        let payload: Data
        if path == "/health" {
            Self.lastHealthRequest = request
            payload = Data(Self.health.utf8)
        } else {
            Self.lastChatRequest = request
            Self.chatBody = Self.readBody(request)
            let reply: [String: Any] = ["choices": [["message": ["content": Self.answer]]]]
            payload = (try? JSONSerialization.data(withJSONObject: reply)) ?? Data()
        }
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: payload)
        client?.urlProtocolDidFinishLoading(self)
    }

    /// URLProtocol gövdeyi akışa çevirebilir; ikisini de dene.
    static func readBody(_ request: URLRequest) -> Data? {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }

    static func lastChatBody() throws -> [String: Any] {
        let data = try #require(chatBody)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private static func contentParts() -> [[String: Any]] {
        guard let body = try? lastChatBody(),
              let messages = body["messages"] as? [[String: Any]],
              let parts = messages.first?["content"] as? [[String: Any]] else { return [] }
        return parts
    }

    static func promptText() -> String? {
        contentParts().first { $0["type"] as? String == "text" }?["text"] as? String
    }

    static func imageData() -> Data? {
        let prefix = "data:image/png;base64,"
        guard let part = contentParts().first(where: { $0["type"] as? String == "image_url" }),
              let url = (part["image_url"] as? [String: Any])?["url"] as? String,
              url.hasPrefix(prefix) else { return nil }
        return Data(base64Encoded: String(url.dropFirst(prefix.count)))
    }
}

@Suite(.serialized)
struct GozcuClientTests {

    init() { FakeServer.reset() }

    private func client() -> GozcuClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FakeServer.self]
        return GozcuClient(address: "127.0.0.1:8080", session: URLSession(configuration: config))!
    }

    private func solidImage(width: Int = 100, height: Int = 200) -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    @Test func sendsTrainingPromptImageAndHealthModel() async throws {
        let items = try await client().items(in: solidImage(width: 1179, height: 2556))
        #expect(items.count == 1)
        let body = try FakeServer.lastChatBody()
        #expect(body["model"] as? String == "mlx-community/X-8bit")
        #expect(body["temperature"] as? Double == 0)
        #expect(body["max_tokens"] as? Int == 3000)
        #expect(FakeServer.promptText() == GozcuClient.prompt)
        let png = try #require(FakeServer.imageData())
        let sent = try #require(CGImageSourceCreateWithData(png as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })
        #expect((sent.width, sent.height) == (621, 1344))
        #expect(FakeServer.lastChatRequest?.timeoutInterval == 180)
        #expect(FakeServer.lastHealthRequest?.timeoutInterval == 5)
    }

    @Test func unreachableWhenHealthFails() async {
        FakeServer.failure = .cannotConnectToHost
        await #expect(throws: GozcuError.unreachable) { try await client().items(in: solidImage()) }
    }

    @Test func notReadyWhenModelIsLoading() async {
        FakeServer.health = #"{"model_ready":false,"loaded_model":null}"#
        await #expect(throws: GozcuError.notReady) { try await client().items(in: solidImage()) }
    }

    @Test func garbageAnswerIsUnreadable() async {
        FakeServer.answer = "bilmiyorum"
        await #expect(throws: GozcuError.unreadableAnswer) { try await client().items(in: solidImage()) }
    }

    @Test func cancellationIsNotReportedAsUnreachable() async {
        FakeServer.failure = .cancelled
        await #expect(throws: CancellationError.self) { try await client().items(in: solidImage()) }
    }

    @Test func addressGetsHttpPrefix() {
        #expect(GozcuClient(address: " 192.168.1.24:8080 ")?.baseURL.absoluteString == "http://192.168.1.24:8080")
        #expect(GozcuClient(address: "http://127.0.0.1:8080")?.baseURL.absoluteString == "http://127.0.0.1:8080")
        #expect(GozcuClient(address: "") == nil)
    }
}
