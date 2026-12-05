import Foundation

enum ServiceError: LocalizedError {
    case invalidURL(String)
    case missingConfig(String)
    case httpError(Int, String)
    case invalidResponse(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL(let url):
            return "无效的接口地址：\(url)"
        case .missingConfig(let msg):
            return msg
        case .httpError(let code, let body):
            return "接口返回错误 (HTTP \(code))：\(body)"
        case .invalidResponse(let msg):
            return "解析响应失败：\(msg)"
        }
    }
}

struct TextLLMService: Sendable {
    static func resolveChatCompletionsURL(from rawBaseURL: String) throws -> URL {
        let trimmed = rawBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !trimmed.isEmpty else {
            throw ServiceError.invalidURL(rawBaseURL)
        }

        let finalString: String
        if trimmed.hasSuffix("/chat/completions") {
            finalString = trimmed
        } else if let parsed = URL(string: trimmed), parsed.path.isEmpty || parsed.path == "/" {
            finalString = "\(trimmed)/v1/chat/completions"
        } else {
            finalString = "\(trimmed)/chat/completions"
        }

        guard let url = URL(string: finalString) else {
            throw ServiceError.invalidURL(finalString)
        }
        return url
    }

    func splitTopic(
        topic: String,
        systemPrompt: String,
        config: TextLLMConfig
    ) async throws -> TitleSplitResult {
        guard config.isConfigured else {
            throw ServiceError.missingConfig("请先在「API 配置」中填写文本大模型的 Base URL、API Key 和 Model。")
        }

        let url = try Self.resolveChatCompletionsURL(from: config.baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")

        let payload: [String: Any] = [
            "model": config.model.trimmingCharacters(in: .whitespacesAndNewlines),
            "temperature": config.temperature,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": "视频主题：\(topic)"]
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ServiceError.invalidResponse("非 HTTP 响应")
        }

        guard (200..<300).contains(http.statusCode) else {
            let errText = Self.extractErrorMessage(from: data) ?? String(data: data, encoding: .utf8) ?? "未知错误"
            throw ServiceError.httpError(http.statusCode, errText)
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let firstChoice = choices.first,
              let message = firstChoice["message"] as? [String: Any],
              let content = Self.extractContentText(from: message["content"]) else {
            throw ServiceError.invalidResponse("响应中缺少 choices[0].message.content")
        }

        return try Self.parseTitleSplitJSON(from: content, fallbackTopic: topic)
    }

    func testConnection(config: TextLLMConfig) async throws -> String {
        guard config.isConfigured else {
            throw ServiceError.missingConfig("请先填写 Base URL、API Key 和 Model。")
        }

        let url = try Self.resolveChatCompletionsURL(from: config.baseURL)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")

        let payload: [String: Any] = [
            "model": config.model.trimmingCharacters(in: .whitespacesAndNewlines),
            "max_tokens": 16,
            "messages": [
                ["role": "user", "content": "Reply with OK"]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ServiceError.invalidResponse("非 HTTP 响应")
        }
        guard (200..<300).contains(http.statusCode) else {
            let errText = Self.extractErrorMessage(from: data) ?? String(data: data, encoding: .utf8) ?? "未知错误"
            throw ServiceError.httpError(http.statusCode, errText)
        }

        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let choices = json["choices"] as? [[String: Any]],
           let msg = choices.first?["message"] as? [String: Any],
           let text = Self.extractContentText(from: msg["content"]) {
            return "连接成功（模型回复：\(text.trimmingCharacters(in: .whitespacesAndNewlines))）"
        }
        return "连接成功 (HTTP \(http.statusCode))"
    }

    private static func extractContentText(from value: Any?) -> String? {
        if let str = value as? String {
            return str
        }
        if let parts = value as? [[String: Any]] {
            let texts = parts.compactMap { $0["text"] as? String }
            return texts.isEmpty ? nil : texts.joined(separator: "\n")
        }
        return nil
    }

    static func parseTitleSplitJSON(from rawText: String, fallbackTopic: String) throws -> TitleSplitResult {
        var cleaned = rawText.trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip <think>...</think> reasoning blocks if present
        if let thinkRange = cleaned.range(of: #"(?s)<think>.*?</think>"#, options: .regularExpression) {
            cleaned.removeSubrange(thinkRange)
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Strip markdown code fences
        if cleaned.hasPrefix("```") {
            let lines = cleaned.components(separatedBy: .newlines)
            let filtered = lines.filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("```") }
            cleaned = filtered.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Extract JSON substring between first { and last }
        if let start = cleaned.firstIndex(of: "{"),
           let end = cleaned.lastIndex(of: "}"),
           start <= end {
            let jsonSlice = String(cleaned[start...end])
            if let jsonData = jsonSlice.data(using: .utf8),
               let decoded = try? JSONDecoder().decode(TitleSplitResult.self, from: jsonData) {
                let main = decoded.mainTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                let sub = decoded.subTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                if !main.isEmpty {
                    return TitleSplitResult(mainTitle: main, subTitle: sub)
                }
            }
        }

        // Fallback: split lines if model didn't return valid JSON
        let nonEmptyLines = cleaned
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if nonEmptyLines.count >= 2 {
            return TitleSplitResult(mainTitle: nonEmptyLines[0], subTitle: nonEmptyLines[1])
        }
        if let first = nonEmptyLines.first {
            return TitleSplitResult(mainTitle: first, subTitle: fallbackTopic)
        }
        throw ServiceError.invalidResponse("无法从文本模型输出中解析主副标题：\(rawText)")
    }

    static func extractErrorMessage(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let err = json["error"] as? [String: Any], let message = err["message"] as? String {
            return message
        }
        if let message = json["message"] as? String {
            return message
        }
        return nil
    }
}
