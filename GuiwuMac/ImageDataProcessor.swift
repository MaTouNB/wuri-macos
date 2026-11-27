import AppKit
import Foundation

enum ImageDataProcessor {
    static func normalizedJPEGData(
        from sourceData: Data,
        maximumDimension: CGFloat = 1_200
    ) throws -> Data {
        guard let sourceImage = NSImage(data: sourceData),
              sourceImage.size.width > 0,
              sourceImage.size.height > 0 else {
            throw ImageDataProcessorError.invalidImage
        }

        let scale = min(
            1,
            maximumDimension / max(sourceImage.size.width, sourceImage.size.height)
        )
        let targetSize = NSSize(
            width: max(1, floor(sourceImage.size.width * scale)),
            height: max(1, floor(sourceImage.size.height * scale))
        )

        let resizedImage = NSImage(size: targetSize)
        resizedImage.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        sourceImage.draw(
            in: NSRect(origin: .zero, size: targetSize),
            from: NSRect(origin: .zero, size: sourceImage.size),
            operation: .copy,
            fraction: 1
        )
        resizedImage.unlockFocus()

        guard let tiffData = resizedImage.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let jpegData = bitmap.representation(
                using: .jpeg,
                properties: [.compressionFactor: 0.78]
              ),
              jpegData.count <= 3_000_000 else {
            throw ImageDataProcessorError.cannotProcess
        }

        return jpegData
    }
}

enum ImageDataProcessorError: LocalizedError {
    case invalidImage
    case cannotProcess

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            "所选文件不是可读取的图片。"
        case .cannotProcess:
            "图片处理失败或压缩后仍然过大。"
        }
    }
}
