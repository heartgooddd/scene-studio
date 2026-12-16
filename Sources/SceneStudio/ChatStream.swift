import Foundation

typealias JSONObject = [String: Any]

/// A Chatflow can emit message_file before message_end and workflow_finished
/// on either side of the final message. Prefer the final message's file list.
struct ChatStream {
    private var finalFiles: [String] = []
    private var attachments: [String] = []
    private var answer = ""
    private var nodeError: String?
    private var ended = false
    private var workflowRunning = false
    var isComplete: Bool { ended && !workflowRunning }

    mutating func consume(_ line: String) throws -> String? {
        guard line.hasPrefix("data:") else { return nil }
        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
        guard !payload.isEmpty, payload != "[DONE]", payload != "ping" else { return nil }
        guard let object = try? JSONSerialization.jsonObject(with: Data(payload.utf8)) as? JSONObject,
              let event = object["event"] as? String else {
            throw StudioError("无法解析 Dify 的流式响应。")
        }
        let data = object["data"] as? JSONObject ?? [:]
        switch event {
        case "workflow_started":
            workflowRunning = true
        case "node_started", "iteration_started", "loop_started":
            return data["title"] as? String ?? data["node_name"] as? String
        case "node_finished", "iteration_completed", "loop_completed":
            if data["status"] as? String == "failed" {
                nodeError = Self.errorText(data) ?? nodeError
            }
        case "workflow_finished":
            workflowRunning = false
            if let status = data["status"] as? String, ["failed", "stopped", "canceled"].contains(status) {
                throw StudioError(Self.errorText(data) ?? nodeError ?? "Dify 工作流未完成。")
            }
        case "error":
            throw StudioError(Self.errorText(object) ?? Self.errorText(data) ?? nodeError ?? payload)
        case "message", "agent_message":
            answer += object["answer"] as? String ?? ""
        case "message_replace":
            answer = object["answer"] as? String ?? answer
        case "message_file":
            if let url = Self.imageURL(object) { attachments.append(url) }
        case "message_end":
            ended = true
            let metadata = object["metadata"] as? JSONObject
            let files = object["files"] ?? data["files"] ?? metadata?["files"]
            finalFiles = (files as? [Any] ?? []).compactMap(Self.imageURL)
        default:
            break
        }
        return nil
    }

    private static func imageURL(_ value: Any) -> String? {
        if let url = value as? String { return url }
        guard let file = value as? JSONObject, file["belongs_to"] as? String != "user" else { return nil }
        if let type = file["type"] as? String, !type.hasPrefix("image") { return nil }
        for key in ["url", "remote_url", "source_url", "preview_url"] {
            if let url = file[key] as? String, !url.isEmpty { return url }
        }
        return nil
    }

    static func errorText(_ object: JSONObject) -> String? {
        for key in ["message", "error", "error_message", "detail"] {
            if let text = object[key] as? String, !text.isEmpty { return text }
            if let error = object[key] as? JSONObject, let message = error["message"] as? String { return message }
        }
        return nil
    }

    func results() throws -> [String] {
        guard ended else { throw StudioError(nodeError ?? "Dify 连接中断，未收到 message_end。") }
        let urls = finalFiles.isEmpty ? attachments : finalFiles
        guard !urls.isEmpty else {
            let text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
            throw StudioError(nodeError ?? (text.isEmpty ? "Dify 已结束，但没有返回图片地址。" : text))
        }
        return urls
    }
}
