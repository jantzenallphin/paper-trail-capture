//
//  PageThumbnail.swift
//  Paper Trail Capture
//
//  Loads a downsampled thumbnail for a page file using ImageIO, without ever
//  decoding the full-resolution JPEG into memory. Scanned pages are multi-megapixel;
//  a grid of full-size decodes would blow past the memory budget and get the app
//  jettisoned. The heavy work runs off the main actor and only `Data` (Sendable)
//  crosses back, keeping this clean under strict concurrency.
//

import SwiftUI
import ImageIO
import UniformTypeIdentifiers

struct PageThumbnail: View {
    let url: URL
    var maxPixel: CGFloat = 300

    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle()
                    .fill(.quaternary)
                    .overlay { ProgressView() }
            }
        }
        .task(id: url) {
            let target = maxPixel * displayScale
            let data = await Task.detached(priority: .utility) {
                PageThumbnail.thumbnailData(url: url, maxPixel: target)
            }.value
            guard !Task.isCancelled else { return } // cell scrolled away / url changed
            if let data {
                image = UIImage(data: data)
            }
        }
    }

    /// Produce a downsampled thumbnail as PNG data, decoded straight from the file at
    /// the target pixel size. `nonisolated` so it can run on a background executor.
    nonisolated private static func thumbnailData(url: URL, maxPixel: CGFloat) -> Data? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }

        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, maxPixel)
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else {
            return nil
        }

        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data, UTType.png.identifier as CFString, 1, nil
        ) else {
            return nil
        }
        CGImageDestinationAddImage(destination, cgImage, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
