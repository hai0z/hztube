import Foundation
import ImageIO
import SwiftUI
import UIKit

// MARK: - Synchronous Memory Cache (Zero Scroll Flicker)

final class ImageMemoryCache: @unchecked Sendable {
    static let shared = ImageMemoryCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 400
        cache.totalCostLimit = 96 * 1024 * 1024
    }

    static func cacheKey(urlString: String, maxPixelSize: Int) -> NSString {
        "\(urlString)#\(maxPixelSize)" as NSString
    }

    func image(for urlString: String, maxPixelSize: Int) -> UIImage? {
        cache.object(forKey: Self.cacheKey(urlString: urlString, maxPixelSize: maxPixelSize))
    }

    func set(_ image: UIImage, for urlString: String, maxPixelSize: Int) {
        let cost: Int = {
            if let cg = image.cgImage {
                return cg.bytesPerRow * cg.height
            }
            return Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        }()
        cache.setObject(image, forKey: Self.cacheKey(urlString: urlString, maxPixelSize: maxPixelSize), cost: max(1, cost))
    }
}

// MARK: - 120Hz Off-Main-Thread ImageIO Downsampling Pipeline

actor ImageCacheService {
    static let shared = ImageCacheService()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(
            memoryCapacity: 40 * 1024 * 1024,
            diskCapacity: 240 * 1024 * 1024,
            directory: nil
        )
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 15
        config.httpMaximumConnectionsPerHost = 8
        return URLSession(configuration: config)
    }()

    private var inFlight: [String: Task<UIImage?, Never>] = [:]

    func loadImage(from urlString: String, referer: String, maxPixelSize: Int = 540) async -> UIImage? {
        if let cached = ImageMemoryCache.shared.image(for: urlString, maxPixelSize: maxPixelSize) {
            return cached
        }

        let key = "\(urlString)#\(maxPixelSize)"
        if let existingTask = inFlight[key] {
            return await existingTask.value
        }

        let session = self.session
        let task = Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let url = URL(string: urlString) else { return nil }
            var request = URLRequest(url: url)
            request.setValue(JavHDzService.userAgent, forHTTPHeaderField: "User-Agent")
            if !referer.isEmpty {
                request.setValue("\(referer)/", forHTTPHeaderField: "Referer")
            }

            do {
                let (data, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    return nil
                }
                guard let decoded = Self.downsampleAndDecode(data: data, maxPixelSize: maxPixelSize) else {
                    return nil
                }
                ImageMemoryCache.shared.set(decoded, for: urlString, maxPixelSize: maxPixelSize)
                return decoded
            } catch {
                return nil
            }
        }

        inFlight[key] = task
        let image = await task.value
        inFlight.removeValue(forKey: key)
        return image
    }

    private static func downsampleAndDecode(data: Data, maxPixelSize: Int) -> UIImage? {
        let sourceOpts: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let src = CGImageSourceCreateWithData(data as CFData, sourceOpts as CFDictionary) else {
            return UIImage(data: data)
        }
        let clamped = max(120, maxPixelSize)
        let thumbOpts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: clamped
        ]
        if let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbOpts as CFDictionary) {
            return UIImage(cgImage: cg)
        }
        return UIImage(data: data)
    }
}

// MARK: - Single-Pass CachedAsyncImage (Zero GeometryReader, 120Hz Smooth)

struct CachedAsyncImage: View {
    let urlString: String?
    var contentMode: ContentMode = .fill
    var maxPixelSize: Int = 540

    @Environment(AppStore.self) private var store
    @State private var uiImage: UIImage?

    init(urlString: String?, contentMode: ContentMode = .fill, maxPixelSize: Int = 540) {
        self.urlString = urlString
        self.contentMode = contentMode
        self.maxPixelSize = maxPixelSize
        let initial: UIImage? = {
            guard let urlString, !urlString.isEmpty else { return nil }
            return ImageMemoryCache.shared.image(for: urlString, maxPixelSize: maxPixelSize)
        }()
        _uiImage = State(initialValue: initial)
    }

    var body: some View {
        Group {
            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Color(uiColor: .tertiarySystemFill)
                    .overlay {
                        Image(systemName: "film")
                            .font(.callout)
                            .foregroundStyle(.quaternary)
                    }
            }
        }
        .task(id: urlString) {
            guard let urlString, !urlString.isEmpty else {
                uiImage = nil
                return
            }
            if let cached = ImageMemoryCache.shared.image(for: urlString, maxPixelSize: maxPixelSize) {
                if uiImage !== cached { uiImage = cached }
                return
            }
            let fetched = await ImageCacheService.shared.loadImage(
                from: urlString,
                referer: store.currentBaseURL,
                maxPixelSize: maxPixelSize
            )
            if !Task.isCancelled, let fetched {
                uiImage = fetched
            }
        }
    }
}
