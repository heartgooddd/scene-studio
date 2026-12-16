import AppKit
import ImageIO
import Observation

enum ImageRatio: String, CaseIterable {
    case square = "1:1", portrait = "3:4", landscape = "4:3", tall = "2:3"
    case wide = "3:2", widescreen = "16:9", vertical = "9:16"

    var value: CGFloat {
        let parts = rawValue.split(separator: ":").compactMap { Int($0) }
        return CGFloat(parts[0]) / CGFloat(parts[1])
    }
}

enum SceneType: String, CaseIterable {
    case both = "两种都要", product = "纯商品展示场景", interaction = "人机交互场景"
}

struct Results {
    let ratio: ImageRatio
    let images: [SceneImage]
    let errors: [String]
}

enum Phase {
    case waiting
    case generating(ratio: ImageRatio, count: Int, step: String)
    case complete(Results)
    case failed(String)

    var title: String {
        switch self {
        case .waiting: "待生成"
        case .generating(_, _, let step): "生成中 · \(step)"
        case .complete: "完成"
        case .failed: "失败"
        }
    }

    var isBusy: Bool {
        if case .generating = self { return true }
        return false
    }
}

@MainActor @Observable
final class Studio {
    var ratio = ImageRatio.square
    var scene = SceneType.both
    var count = 2
    var notes = ""
    private var original: Data?
    private(set) var image: NSImage?
    private(set) var phase = Phase.waiting

    func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "选择"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        loadImage(url)
    }

    func loadImage(_ url: URL) {
        guard !phase.isBusy else { return }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 2048
        ]
        guard url.isFileURL, let bytes = try? Data(contentsOf: url),
              let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let preview = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else {
            original = nil
            image = nil
            phase = .failed("无法读取这张图片，请重新选择。")
            return
        }
        original = bytes
        image = NSImage(cgImage: preview, size: .zero)
        phase = .waiting
    }

    func generate() async {
        guard !phase.isBusy else { return }
        guard let original else {
            phase = .failed("请先上传商品图片。")
            return
        }
        let settings: APISettings
        do {
            settings = try CredentialStore.dify.load()
        } catch {
            phase = .failed("无法读取钥匙串，请检查访问权限后重新打开设置。")
            return
        }

        let ratio = self.ratio
        let count = self.count
        func update(_ step: String) {
            phase = .generating(ratio: ratio, count: count, step: step)
        }
        func safeMessage(_ error: Error) -> String {
            let key = settings.key.trimmingCharacters(in: .whitespacesAndNewlines)
            return key.isEmpty ? error.localizedDescription :
                error.localizedDescription.replacingOccurrences(of: key, with: "••••")
        }

        do {
            let client = try DifyClient(settings: settings)
            update("读取 Chatflow 配置")
            let ratioVariable = try await client.ratioVariable()
            update(original.count > 3_000_000 ? "压缩图片" : "准备图片")
            let upload = try await UploadImage.prepare(original)
            update("上传商品图片")
            let fileID = try await client.upload(upload)
            update("等待 Chatflow")
            let urls = try await client.generate(fileID: fileID, ratioVariable: ratioVariable, ratio: ratio.rawValue,
                scene: scene.rawValue, count: count, notes: notes, progress: update)

            var images: [SceneImage] = []
            var errors: [String] = []
            for (index, url) in urls.enumerated() {
                update("读取结果 \(index + 1)/\(urls.count)")
                do {
                    let data = try await client.download(url)
                    images.append(try SceneImage(data: data))
                } catch {
                    errors.append("第 \(index + 1) 张：\(safeMessage(error))")
                }
            }
            if images.isEmpty {
                phase = .failed(errors.joined(separator: "\n"))
            } else {
                phase = .complete(Results(ratio: ratio, images: images, errors: errors))
            }
        } catch {
            phase = .failed(safeMessage(error))
        }
    }
}
