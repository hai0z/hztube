import Foundation
import SwiftUI
import UIKit

// MARK: - Memory + Disk Image Cache with Referer Support

actor ImageCacheService {
    static let shared = ImageCacheService()

    private let memoryCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 180
        cache.totalCostLimit = 120 * 1024 * 1024
        return cache
    }()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(
            memoryCapacity: 60 * 1024 * 1024,
            diskCapacity: 250 * 1024 * 1024,
            directory: nil
        )
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.timeoutIntervalForRequest = 15
        config.httpMaximumConnectionsPerHost = 8
        return URLSession(configuration: config)
    }()

    private var inFlight: [String: Task<UIImage?, Never>] = [:]

    func cachedImage(for urlString: String) -> UIImage? {
        memoryCache.object(forKey: urlString as NSString)
    }

    func loadImage(from urlString: String, referer: String) async -> UIImage? {
        if let cached = memoryCache.object(forKey: urlString as NSString) {
            return cached
        }

        if let existingTask = inFlight[urlString] {
            return await existingTask.value
        }

        let task = Task<UIImage?, Never> {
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
                if let image = UIImage(data: data) {
                    let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
                    memoryCache.setObject(image, forKey: urlString as NSString, cost: cost)
                    return image
                }
            } catch {
                return nil
            }
            return nil
        }

        inFlight[urlString] = task
        let image = await task.value
        inFlight[urlString] = nil
        return image
    }
}

// MARK: - SwiftUI CachedAsyncImage

struct CachedAsyncImage: View {
    let urlString: String?
    var contentMode: ContentMode = .fill

    @Environment(AppStore.self) private var store
    @State private var uiImage: UIImage?
    @State private var isLoading = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let uiImage {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                        .transition(.opacity.animation(.easeOut(duration: 0.22)))
                } else {
                    Rectangle()
                        .fill(Color(.secondarySystemFill))
                        .overlay {
                            if isLoading {
                                ShimmerOverlay()
                            } else {
                                Image(systemName: "film")
                                    .font(.title3)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .task(id: urlString) {
            await load()
        }
    }

    private func load() async {
        guard let urlString, !urlString.isEmpty else {
            uiImage = nil
            isLoading = false
            return
        }

        if let cached = await ImageCacheService.shared.cachedImage(for: urlString) {
            uiImage = cached
            isLoading = false
            return
        }

        isLoading = true
        let fetched = await ImageCacheService.shared.loadImage(
            from: urlString,
            referer: store.currentBaseURL
        )
        if !Task.isCancelled {
            withAnimation(.easeOut(duration: 0.22)) {
                uiImage = fetched
                isLoading = false
            }
        }
    }
}

// MARK: - Smooth Shimmer Placeholder

struct ShimmerOverlay: View {
    @State private var phase: CGFloat = -1

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .white.opacity(0.16), location: 0.5),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .frame(width: width * 1.4)
            .offset(x: phase * width * 1.4)
            .onAppear {
                withAnimation(.linear(duration: 1.35).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
        }
        .clipped()
    }
}
