import Foundation
import ImageIO
import UniformTypeIdentifiers

enum PhotoCompressor {
    /// Enough to read a bill, at a few hundred kilobytes.
    static let maxPixels = 1600
    static let quality = 0.6

    /// Shrinks a photo without loading it at full size. Only the pixels are
    /// copied, so the location and other details in the original are left out.
    @concurrent
    static func jpeg(from original: Data) async -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true, // turns it the right way up
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        let output = NSMutableData()
        guard let source = CGImageSourceCreateWithData(original as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }
}
