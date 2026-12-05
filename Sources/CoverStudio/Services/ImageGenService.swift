import Foundation

struct ImageGenService: Sendable {
    static func resolveGenerationsURL(from rawBaseURL: String) throws -> URL {
        let trimmed = rawBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !trimmed.isEmpty else {
            throw ServiceError.invalidURL(rawBaseURL)
        }

        let finalString: String
        if trimmed.hasSuffix("/images/generations") {
            finalString = trimmed
        } else if let parsed = URL(string: trimmed), parsed.path.isEmpty || parsed.path == "/" {
            finalString = "\(trimmed)/api/v3/images/generations"
        } else {
            finalString = "\(trimmed)/images/generations"
        }

        guard let url = URL(string: finalString) else {
            throw ServiceError.invalidURL(finalString)
        }
        return url
    }

    static func resolveModelsURL(from rawBaseURL: String) throws -> URL {
        let trimmed = rawBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !trimmed.isEmpty else {
            throw ServiceError.invalidURL(rawBaseURL)
        }

        let base: String
        if trimmed.hasSuffix("/images/generations") {
            base = String(trimmed.dropLast("/images/generations".count))
        } else if let parsed = URL(string: trimmed), parsed.path.isEmpty || parsed.path == "/" {
            base = "\(trimmed)/api/v3"
        } else {
            base = trimmed
        }

        guard let url = URL(string: "\(base)/models") else {
            throw ServiceError.invalidURL("\(base)/models")
        }
        return url
    }

    func generateImage(
        prompt: String,
        referenceImageDataURI: String?,
        size: String,
        config: ImageGenConfig
    ) async throws -> Data {
        guard config.isConfigured else {
            throw ServiceError.missingConfig("请先在「API 配置」中填写生图模型的 Base URL、API Key 和 Model ID。")
        }

        let url = try Self.resolveGenerationsURL(from: config.baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = max(60, config.timeoutSeconds)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")

        var payload: [String: Any] = [
            "model": config.model.trimmingCharacters(in: .whitespacesAndNewlines),
            "prompt": prompt,
            "size": size.trimmingCharacters(in: .whitespacesAndNewlines),
            "watermark": !config.disableWatermark,
            "response_format": "b64_json"
        ]

        if let referenceImageDataURI, !referenceImageDataURI.isEmpty {
            payload["image"] = referenceImageDataURI
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ServiceError.invalidResponse("非 HTTP 响应")
        }

        guard (200..<300).contains(http.statusCode) else {
            let errText = TextLLMService.extractErrorMessage(from: data) ?? String(data: data, encoding: .utf8) ?? "未知错误"
            throw ServiceError.httpError(http.statusCode, errText)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = json["data"] as? [[String: Any]],
              let first = items.first else {
            throw ServiceError.invalidResponse("响应中缺少 data[0] 图像数据")
        }

        if let b64 = first["b64_json"] as? String, !b64.isEmpty {
            // Strip potential data URI prefix if a proxy includes one
            let pureB64 = b64.components(separatedBy: ",").last ?? b64
            guard let imgData = Data(base64Encoded: pureB64) else {
                throw ServiceError.invalidResponse("Base64 图像解码失败")
            }
            return imgData
        }

        if let urlString = first["url"] as? String, let imageURL = URL(string: urlString) {
            let (downloaded, dlResp) = try await URLSession.shared.data(from: imageURL)
            if let dlHttp = dlResp as? HTTPURLResponse, !(200..<300).contains(dlHttp.statusCode) {
                throw ServiceError.httpError(dlHttp.statusCode, "下载生成图片失败")
            }
            return downloaded
        }

        throw ServiceError.invalidResponse("响应中既无 b64_json 也无 url")
    }

    func testConnection(config: ImageGenConfig) async throws -> String {
        guard config.isConfigured else {
            throw ServiceError.missingConfig("请先填写生图 Base URL、API Key 和 Model ID。")
        }

        let url = try Self.resolveModelsURL(from: config.baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue("Bearer \(config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ServiceError.invalidResponse("非 HTTP 响应")
        }

        guard (200..<300).contains(http.statusCode) else {
            let errText = TextLLMService.extractErrorMessage(from: data) ?? String(data: data, encoding: .utf8) ?? "未知错误"
            throw ServiceError.httpError(http.statusCode, errText)
        }

        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let list = json["data"] as? [[String: Any]] {
            let targetModel = config.model.trimmingCharacters(in: .whitespacesAndNewlines)
            let found = list.contains { ($0["id"] as? String) == targetModel }
            if found {
                return "连接成功，已找到模型 \(targetModel)"
            }
            return "连接成功（共 \(list.count) 个可用模型；请确认模型 ID \(targetModel) 拼写正确）"
        }
        return "连接成功 (HTTP \(http.statusCode))"
    }
}
