import Foundation
import MSnipCore

/// 通用大模型翻译协议适配器：
/// 支持 OpenAI 兼容协议（含 SSE 实时流式输出）、Anthropic Claude `/v1/messages` 及 Google Gemini 原生协议。
enum LLMTranslator {
    enum LLMError: LocalizedError {
        case invalidEndpoint(String)
        case httpError(Int, String)
        case emptyResponse

        var errorDescription: String? {
            switch self {
            case .invalidEndpoint(let ep): return L("无效的大模型接口地址：%@", ep)
            case .httpError(let code, let msg): return L("大模型请求失败 (HTTP %@)：%@", code, msg)
            case .emptyResponse: return L("大模型未返回有效译文")
            }
        }
    }

    static func translateStream(
        text: String,
        source: TranslationSourceLang = .auto,
        target: TranslationTargetLang,
        mode: TranslationTaskMode = .translate,
        profile: TranslationProviderProfile,
        onChunk: (@Sendable (String) -> Void)? = nil
    ) async throws -> String {
        let prompts = mode.llmPrompts(
            text: text,
            source: source,
            target: target,
            customSystemPrompt: profile.systemPrompt
        )
        return try await dispatchLLM(
            system: prompts.system,
            user: prompts.user,
            profile: profile,
            stream: onChunk != nil,
            onChunk: onChunk
        )
    }

    /// 单次请求批量翻译多行 OCR 框文本（保持行号严格一一对应，供页内原位覆盖翻译使用）
    static func translateBatchLines(
        lines: [String],
        source: TranslationSourceLang = .auto,
        target: TranslationTargetLang,
        profile: TranslationProviderProfile
    ) async throws -> [String] {
        guard !lines.isEmpty else { return [] }
        if lines.count == 1 {
            let single = try await translateStream(text: lines[0], source: source, target: target, profile: profile)
            return [single.trimmingCharacters(in: .whitespacesAndNewlines)]
        }

        let resolved = TranslationTargetLang.resolve(source: source, target: target, sampleText: lines.joined(separator: "\n"))
        let targetName = resolved.concreteTarget.promptLanguageName
        let packed = lines.enumerated().map { "⟦\($0.offset + 1)⟧ \($0.element)" }.joined(separator: "\n")
        let fromClause = source.promptLanguageName.map { " from \($0)" } ?? ""
        let sys = """
        You are a precise UI screenshot translator. Translate each numbered line ⟦1⟧, ⟦2⟧, ...\(fromClause) into \(targetName). Keep EVERY ⟦N⟧ marker at the start of its corresponding line so the line count matches 1-to-1. Output ONLY the numbered translated lines.
        """
        let raw = try await dispatchLLM(system: sys, user: packed, profile: profile, stream: false, onChunk: nil)
        return LLMProtocolHelpers.unpackNumberedLines(raw, original: lines)
    }

    /// 统一四协议同步构包 + 单条异步执行管线（含 OpenAI Chat / Responses 400 兼容参数自动重试）
    private static func dispatchLLM(
        system: String,
        user: String,
        profile: TranslationProviderProfile,
        stream: Bool,
        onChunk: (@Sendable (String) -> Void)?
    ) async throws -> String {
        let modelName = defaultModelName(for: profile)
        let omitTemp = LLMProtocolHelpers.modelRequiresDefaultTemperature(modelName)
        let noSystem = LLMProtocolHelpers.modelDisallowsSystemRole(modelName)
        let first = try buildRequest(
            system: system, user: user, profile: profile, modelName: modelName,
            stream: stream, includeTemp: !omitTemp, includeSystem: !noSystem, includeStore: true
        )
        do {
            return try await executeRequest(first.request, format: first.format, stream: stream, onChunk: onChunk)
        } catch let LLMError.httpError(code, msg) where code == 400 && (profile.kind == .openAICompatible || profile.kind == .openAIResponses) {
            let lower = msg.lowercased()
            let forceStream = (profile.kind == .openAIResponses) && !stream && lower.contains("stream")
            let dropTemp = !omitTemp && lower.contains("temperature")
            let dropSys = (profile.kind == .openAICompatible) && !noSystem && lower.contains("system")
            let dropStore = (profile.kind == .openAIResponses) && lower.contains("store")
            guard forceStream || dropTemp || dropSys || dropStore else { throw LLMError.httpError(code, msg) }
            let retryStream = stream || forceStream
            let retry = try buildRequest(
                system: system, user: user, profile: profile, modelName: modelName,
                stream: retryStream, includeTemp: !omitTemp && !dropTemp,
                includeSystem: !noSystem && !dropSys, includeStore: !dropStore
            )
            return try await executeRequest(retry.request, format: retry.format, stream: retryStream, onChunk: onChunk)
        }
    }

    private static func defaultModelName(for profile: TranslationProviderProfile) -> String {
        let m = profile.model.trimmingCharacters(in: .whitespacesAndNewlines)
        if !m.isEmpty { return m }
        switch profile.kind {
        case .openAIResponses:     return "gpt-5-mini"
        case .anthropicCompatible: return "claude-3-5-haiku-latest"
        case .geminiNative:        return "gemini-2.5-flash"
        default:                   return "gpt-4o-mini"
        }
    }

    private static func buildRequest(
        system: String,
        user: String,
        profile: TranslationProviderProfile,
        modelName: String,
        stream: Bool,
        includeTemp: Bool,
        includeSystem: Bool,
        includeStore: Bool
    ) throws -> (request: URLRequest, format: SSEFormat) {
        let key = profile.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let url: URL?
        let format: SSEFormat
        let body: [String: Any]
        var timeout: TimeInterval = 35
        switch profile.kind {
        case .openAICompatible:
            url = TranslationSettingsConfig.resolveChatCompletionsURL(profile.endpoint)
            format = .openAIChat
            let msgs: [[String: String]] = includeSystem
                ? [["role": "system", "content": system], ["role": "user", "content": user]]
                : [["role": "user", "content": "\(system)\n\n\(user)"]]
            var b: [String: Any] = ["model": modelName, "stream": stream, "messages": msgs]
            if includeTemp { b["temperature"] = 0.2 }
            body = b
        case .openAIResponses:
            url = LLMProtocolHelpers.resolveOpenAIResponsesURL(profile.endpoint)
            format = .openAIResponses
            timeout = 40
            var b: [String: Any] = [
                "model": modelName,
                "instructions": system,
                "input": [["type": "message", "role": "user", "content": [["type": "input_text", "text": user]]]],
                "stream": stream
            ]
            if includeStore { b["store"] = false }
            if includeTemp { b["temperature"] = 0.2 }
            body = b
        case .anthropicCompatible:
            url = LLMProtocolHelpers.resolveAnthropicMessagesURL(profile.endpoint)
            format = .anthropic
            body = [
                "model": modelName, "max_tokens": 4096, "stream": stream,
                "system": system, "messages": [["role": "user", "content": user]]
            ]
        case .geminiNative:
            url = LLMProtocolHelpers.resolveGeminiGenerateURL(endpoint: profile.endpoint, model: modelName, stream: stream)
            format = .gemini
            body = [
                "systemInstruction": ["parts": [["text": system]]],
                "contents": [["parts": [["text": user]]]]
            ]
        default:
            url = nil; format = .openAIChat; body = [:]
        }
        guard let targetURL = url else { throw LLMError.invalidEndpoint(profile.endpoint) }
        var req = URLRequest(url: targetURL, timeoutInterval: timeout)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        switch profile.kind {
        case .openAICompatible, .openAIResponses:
            if !key.isEmpty { req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        case .anthropicCompatible:
            if !key.isEmpty { req.setValue(key, forHTTPHeaderField: "x-api-key") }
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        case .geminiNative:
            if !key.isEmpty { req.setValue(key, forHTTPHeaderField: "x-goog-api-key") }
        default:
            break
        }
        applyCustomHeaders(profile.customHeadersJSON, to: &req)
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        return (req, format)
    }

    static func applyCustomHeaders(_ rawJSON: String, to req: inout URLRequest) {
        let s = rawJSON.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, let d = s.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: d) as? [String: String] else { return }
        for (k, v) in dict { req.setValue(v, forHTTPHeaderField: k) }
    }

    static func validateHTTP(_ resp: URLResponse, data: Data) throws {
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let snippet = LLMProtocolHelpers.utf8Snippet(data, maxBytes: 360)
            throw LLMError.httpError(http.statusCode, snippet)
        }
    }
}

// MARK: - SSE 流式解析

/// 四协议通用 SSE 消费器（兼容 Codex 仅流式网关与非流式 JSON 兜底）
extension LLMTranslator {

    enum SSEFormat: Sendable {
        case openAIChat, openAIResponses, anthropic, gemini

        func parseDelta(_ payload: String) -> String? {
            switch self {
            case .openAIChat:      return LLMProtocolHelpers.parseOpenAISSEChunk(payload)
            case .openAIResponses: return LLMProtocolHelpers.parseOpenAIResponsesSSEChunk(payload)
            case .anthropic:       return LLMProtocolHelpers.parseAnthropicSSEChunk(payload)
            case .gemini:          return LLMProtocolHelpers.parseGeminiSSEChunk(payload)
            }
        }

        func extractResponse(from data: Data) -> String? {
            switch self {
            case .openAIChat:      return LLMProtocolHelpers.extractOpenAIResponseText(from: data)
            case .openAIResponses: return LLMProtocolHelpers.extractOpenAIResponsesText(from: data)
            case .anthropic:       return LLMProtocolHelpers.extractAnthropicResponseText(from: data)
            case .gemini:          return LLMProtocolHelpers.extractGeminiResponseText(from: data)
            }
        }
    }

    @inline(never)
    static func executeRequest(
        _ request: URLRequest,
        format: SSEFormat,
        stream: Bool,
        onChunk: (@Sendable (String) -> Void)?
    ) async throws -> String {
        if stream {
            return try await consumeSSEStream(request: request, format: format, onChunk: onChunk)
        }
        let (data, resp) = try await CloudRequestHelper.session.data(for: request)
        try validateHTTP(resp, data: data)
        if let cleaned = format.extractResponse(from: data) { return cleaned }
        if let err = LLMProtocolHelpers.extractErrorMessage(from: data) { throw LLMError.httpError(200, err) }
        throw LLMError.emptyResponse
    }

    /// 通用 SSE 流式消费器（40ms 合并节流；兼容只发 completed 事件或忽略 stream 直接返回 JSON 的网关）
    @inline(never)
    static func consumeSSEStream(
        request: URLRequest,
        format: SSEFormat,
        onChunk: (@Sendable (String) -> Void)?
    ) async throws -> String {
        let (bytes, resp) = try await CloudRequestHelper.session.bytes(for: request)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            var errTxt = ""
            for try await line in bytes.lines { errTxt += line; if errTxt.count > 400 { break } }
            throw LLMError.httpError(http.statusCode, errTxt)
        }
        var full = "", rawFallback = "", doneFallback = "", streamErr: String?
        var lastEmitAt: TimeInterval = 0
        for try await line in bytes.lines {
            try Task.checkCancellation()
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("data:") {
                let payload = t.dropFirst(5).trimmingCharacters(in: .whitespaces)
                if payload == "[DONE]" { break }
                if let delta = format.parseDelta(payload), !delta.isEmpty {
                    full += delta
                    let now = ProcessInfo.processInfo.systemUptime
                    if now - lastEmitAt >= 0.04 {
                        lastEmitAt = now
                        let visible = LLMProtocolHelpers.stripThinkingTags(full)
                        if !visible.isEmpty { onChunk?(visible) }
                    }
                } else if let d = payload.data(using: .utf8) {
                    if full.isEmpty, let fb = format.extractResponse(from: d), !fb.isEmpty { doneFallback = fb }
                    if streamErr == nil { streamErr = LLMProtocolHelpers.extractErrorMessage(from: d) }
                }
            } else if full.isEmpty && rawFallback.count < 65536 {
                rawFallback += line
            }
        }
        var cleaned = LLMProtocolHelpers.stripThinkingTags(full)
        if cleaned.isEmpty && !doneFallback.isEmpty { cleaned = doneFallback }
        if cleaned.isEmpty, let rawData = rawFallback.data(using: .utf8), !rawData.isEmpty {
            if let fallback = format.extractResponse(from: rawData) { cleaned = fallback }
            else if streamErr == nil { streamErr = LLMProtocolHelpers.extractErrorMessage(from: rawData) }
        }
        if cleaned.isEmpty {
            if let err = streamErr { throw LLMError.httpError(200, err) }
            throw LLMError.emptyResponse
        }
        onChunk?(cleaned)
        return cleaned
    }
}

// MARK: - 模型列表自动拉取服务

/// 大模型服务端可用模型列表自动拉取客户端（支持 OpenAI / Anthropic 兼容 `/v1/models` 及 Gemini 原生接口）
enum LLMModelFetcher {
    enum FetchError: LocalizedError {
        case invalidEndpoint
        case httpError(Int, String)
        case emptyList

        var errorDescription: String? {
            switch self {
            case .invalidEndpoint: return L("请先填写有效的接口地址（Base URL）")
            case .httpError(let code, let msg): return L("拉取模型失败 (HTTP %@)：%@", code, msg)
            case .emptyList: return L("服务端未返回可用模型列表，可手动填写模型名")
            }
        }
    }

    static func fetchModels(profile: TranslationProviderProfile) async throws -> [String] {
        let req = try buildModelsRequest(profile: profile)
        let (data, resp) = try await CloudRequestHelper.session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let snippet = LLMProtocolHelpers.utf8Snippet(data, maxBytes: 200)
            throw FetchError.httpError(http.statusCode, snippet)
        }
        let models = LLMProtocolHelpers.parseModelIDs(from: data, kind: profile.kind)
        if models.isEmpty { throw FetchError.emptyList }
        return models
    }

    private static func buildModelsRequest(profile: TranslationProviderProfile) throws -> URLRequest {
        let key = profile.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let url: URL? = switch profile.kind {
        case .openAICompatible, .openAIResponses: LLMProtocolHelpers.resolveOpenAIModelsURL(profile.endpoint)
        case .anthropicCompatible:                LLMProtocolHelpers.resolveAnthropicModelsURL(profile.endpoint)
        case .geminiNative:                       LLMProtocolHelpers.resolveGeminiModelsURL(endpoint: profile.endpoint)
        default:                                  nil
        }
        guard let targetURL = url else { throw FetchError.invalidEndpoint }
        var req = URLRequest(url: targetURL, timeoutInterval: 12)
        req.httpMethod = "GET"
        switch profile.kind {
        case .openAICompatible, .openAIResponses:
            if !key.isEmpty { req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
        case .anthropicCompatible:
            if !key.isEmpty { req.setValue(key, forHTTPHeaderField: "x-api-key") }
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        case .geminiNative:
            if !key.isEmpty { req.setValue(key, forHTTPHeaderField: "x-goog-api-key") }
        default: break
        }
        LLMTranslator.applyCustomHeaders(profile.customHeadersJSON, to: &req)
        return req
    }
}
