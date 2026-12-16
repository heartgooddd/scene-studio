import AppKit
import ImageIO
import UniformTypeIdentifiers

struct StudioError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

struct UploadImage {
    let data: Data
    let mime: String
    let suffix: String

    static func prepare(_ original: Data) async throws -> UploadImage {
        let limit = 3_000_000
        guard let source = CGImageSourceCreateWithData(original as CFData, nil),
              let name = CGImageSourceGetType(source), let type = UTType(name as String) else {
            throw StudioError("无法读取商品图片，请重新选择。")
        }
        if original.count <= limit, [UTType.jpeg, .png, .webP, .gif].contains(type),
           let mime = type.preferredMIMEType, let suffix = type.preferredFilenameExtension {
            return UploadImage(data: original, mime: mime, suffix: suffix)
        }

        // Limit decoding cost, respect EXIF orientation and check the actual encoded size.
        for size in [4096, 3072, 2048, 1536, 1024, 768] {
            try Task.checkCancellation()
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: size
            ]
            guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                  let context = CGContext(data: nil, width: image.width, height: image.height,
                    bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { break }
            let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
            context.setFillColor(gray: 1, alpha: 1)
            context.fill(bounds)
            context.draw(image, in: bounds)
            guard let flattened = context.makeImage() else { break }
            for quality in [0.91, 0.8, 0.68] {
                let buffer = NSMutableData()
                guard let target = CGImageDestinationCreateWithData(buffer, UTType.jpeg.identifier as CFString, 1, nil)
                else { break }
                CGImageDestinationAddImage(target, flattened,
                    [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
                if CGImageDestinationFinalize(target), buffer.length <= limit {
                    return UploadImage(data: buffer as Data, mime: "image/jpeg", suffix: "jpg")
                }
            }
        }
        throw StudioError("无法将图片压缩到 3 MB 以内，请换一张图片。")
    }
}

struct SceneImage: Identifiable {
    let id = UUID()
    let image: NSImage
    private let original: Data
    private let suffix: String

    init(data: Data) throws {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let name = CGImageSourceGetType(source), let type = UTType(name as String),
              type.conforms(to: .image), let suffix = type.preferredFilenameExtension,
              let image = NSImage(data: data), image.isValid else {
            throw StudioError("返回的文件无法解码为图片。")
        }
        self.original = data
        self.image = image
        self.suffix = suffix
    }

    func save() throws -> URL {
        let folder = try FileManager.default.url(for: .downloadsDirectory, in: .userDomainMask,
                                                 appropriateFor: nil, create: true)
        let url = folder.appendingPathComponent("商品场景图-\(id.uuidString).\(suffix)")
        try original.write(to: url, options: .withoutOverwriting)
        return url
    }
}
