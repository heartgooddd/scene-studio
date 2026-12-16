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

struct PreviewBatch {
    let image: NSImage
    let ratio: ImageRatio
    let scene: SceneType
    let count: Int

    func caption(at index: Int) -> String {
        let kind = scene == .both ? (index.isMultiple(of: 2) ? SceneType.product : .interaction) : scene
        return kind.rawValue
    }
}

enum Phase {
    case waiting, generating(PreviewBatch), complete(PreviewBatch), failed(String)

    var title: String {
        switch self {
        case .waiting: "待生成"
        case .generating: "生成中"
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
        guard url.isFileURL, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let preview = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else {
            phase = .failed("无法读取这张图片，请重新选择。")
            return
        }
        image = NSImage(cgImage: preview, size: .zero)
        phase = .waiting
    }

    func generate() async {
        guard !phase.isBusy else { return }
        guard let image else {
            phase = .failed("请先上传商品图片。")
            return
        }
        let batch = PreviewBatch(image: image, ratio: ratio, scene: scene, count: count)
        phase = .generating(batch)
        do {
            try await Task.sleep(for: .seconds(2))
            phase = .complete(batch)
        } catch {
            phase = .waiting
        }
    }
}
