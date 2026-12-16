import Foundation

private final class NoAPIRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct DifyClient {
    private let base: URL
    private let key: String
    private let user = "scene-studio"
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 300
        config.timeoutIntervalForResource = 1800
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        return URLSession(configuration: config)
    }()

    init(settings: APISettings) throws {
        guard let url = URL(string: settings.address), url.host != nil,
              ["https", "http"].contains(url.scheme?.lowercased() ?? ""),
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else {
            throw StudioError("请在右上角「设置」中填写有效的 Dify API 地址。")
        }
        base = url
        key = settings.key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, !key.contains(where: \.isWhitespace) else {
            throw StudioError("请点击右上角的齿轮，在「设置」中填写并保存 Chatflow API 密钥。")
        }
    }

    private func authorizedRequest(_ path: String) -> URLRequest {
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func post(_ path: String, contentType: String) -> URLRequest {
        var request = authorizedRequest(path)
        request.httpMethod = "POST"
        request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        return request
    }

    // The published Chatflow currently calls this field "ration". Follow the
    // published schema if it is renamed, without retrying a billable generation.
    func ratioVariable() async throws -> String {
        let request = authorizedRequest("parameters")
        let (data, response) = try await Self.session.data(for: request, delegate: NoAPIRedirects())
        try Self.validate(response, body: data)
        guard let object = try? JSONSerialization.jsonObject(with: data) as? JSONObject,
              let form = object["user_input_form"] as? [JSONObject] else {
            throw Self.responseError(data, fallback: "无法读取 Dify 应用的输入字段。")
        }
        let names = form.flatMap { $0.values }.compactMap { ($0 as? JSONObject)?["variable"] as? String }
        if names.contains("ratio") { return "ratio" }
        if names.contains("ration") { return "ration" }
        throw StudioError("当前应用缺少图片尺寸字段 ratio 或 ration，请检查 Chatflow 的已发布版本。")
    }

    func upload(_ image: UploadImage) async throws -> String {
        let boundary = "SceneStudio-\(UUID().uuidString)"
        var request = post("files/upload", contentType: "multipart/form-data; boundary=\(boundary)")
        var body = Data()
        func line(_ string: String) { body.append(contentsOf: (string + "\r\n").utf8) }
        line("--\(boundary)")
        line("Content-Disposition: form-data; name=\"user\"")
        line("")
        line(user)
        line("--\(boundary)")
        line("Content-Disposition: form-data; name=\"file\"; filename=\"product.\(image.suffix)\"")
        line("Content-Type: \(image.mime)")
        line("")
        body.append(image.data)
        line("")
        line("--\(boundary)--")
        request.httpBody = body
        let (data, response) = try await Self.session.data(for: request, delegate: NoAPIRedirects())
        try Self.validate(response, body: data)
        guard let file = try? JSONSerialization.jsonObject(with: data) as? JSONObject,
              let id = file["id"] as? String, !id.isEmpty else {
            throw Self.responseError(data, fallback: "Dify 没有返回上传文件 ID。")
        }
        return id
    }

    func generate(fileID: String, ratioVariable: String, ratio: String, scene: String, count: Int, notes: String,
                  progress: @MainActor (String) -> Void) async throws -> [String] {
        let file = ["type": "image", "transfer_method": "local_file", "upload_file_id": fileID]
        let inputs: JSONObject = ["product_image": file, ratioVariable: ratio, "scene": scene, "count": count]
        let query = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        var request = post("chat-messages", contentType: "application/json")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "inputs": inputs, "user": user, "query": query.isEmpty ? "开始生成" : query,
            "response_mode": "streaming", "auto_generate_name": false
        ] as JSONObject)

        let (bytes, response) = try await Self.session.bytes(for: request, delegate: NoAPIRedirects())
        defer { bytes.task.cancel() }
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              http.mimeType != "application/json" else {
            var body = Data()
            for try await byte in bytes { body.append(byte) }
            try Self.validate(response, body: body)
            throw Self.responseError(body, fallback: "Dify 没有返回事件流。")
        }
        var stream = ChatStream()
        for try await line in bytes.lines {
            if let title = try stream.consume(line), !title.isEmpty {
                await progress(title)
            }
            if stream.isComplete { break }
        }
        return try stream.results()
    }

    // Signed output URLs may point at a different host. Never forward API authorization.
    func download(_ address: String) async throws -> Data {
        guard let url = URL(string: address, relativeTo: base.appendingPathComponent(""))?.absoluteURL,
              ["https", "http"].contains(url.scheme?.lowercased() ?? ""), url.host != nil,
              url.user == nil, url.password == nil else {
            throw StudioError("Dify 返回了无效的图片地址。")
        }
        let (data, response) = try await Self.session.data(from: url)
        try Self.validate(response, body: data)
        if response.mimeType == "application/json" {
            throw Self.responseError(data, fallback: "图片下载失败。")
        }
        return data
    }

    private static func validate(_ response: URLResponse, body: Data) throws {
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else {
            throw responseError(body, fallback: "HTTP \(status)")
        }
    }

    private static func responseError(_ data: Data, fallback: String) -> StudioError {
        if let object = try? JSONSerialization.jsonObject(with: data) as? JSONObject,
           let message = ChatStream.errorText(object) { return StudioError(message) }
        return StudioError(data.isEmpty ? fallback : (String(data: data, encoding: .utf8) ?? fallback))
    }
}
