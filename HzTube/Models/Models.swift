import Foundation
import SwiftUI

// MARK: - Site Category

struct SiteCategory: Identifiable, Hashable, Codable, Sendable {
    var id: String { slug }
    let slug: String
    let label: String
    let path: String
    let symbolName: String

    static let allCategories: [SiteCategory] = [
        SiteCategory(slug: "video", label: "Mới nhất", path: "/video/", symbolName: "sparkles"),
        SiteCategory(slug: "trending", label: "Thịnh hành", path: "/trending/", symbolName: "flame.fill"),
        SiteCategory(slug: "censored", label: "Có che", path: "/category/censored-2/", symbolName: "checkmark.shield.fill"),
        SiteCategory(slug: "uncensored", label: "Không che", path: "/category/uncensored-3/", symbolName: "bolt.fill"),
        SiteCategory(slug: "beauty", label: "Gái xinh", path: "/category/beauty-4/", symbolName: "heart.fill")
    ]
}

// MARK: - Movie

struct Movie: Identifiable, Hashable, Codable, Sendable {
    var id: String { url }
    let site: String
    let title: String
    let url: String
    let thumbnail: String?
    let view: String?
    let ribbon: String?
    let code: String?

    var isVietsub: Bool {
        let lowerTitle = title.lowercased()
        let lowerRibbon = (ribbon ?? "").lowercased()
        return lowerTitle.contains("vietsub")
            || lowerTitle.contains("thuyết minh")
            || lowerRibbon.contains("sub")
            || lowerRibbon.contains("thuyết minh")
    }

    var resolutionTag: String {
        let upper = title.uppercased()
        if upper.contains("4K") || upper.contains("2160P") {
            return "4K"
        }
        if upper.contains("FHD") || upper.contains("1080P") {
            return "FHD"
        }
        if let ribbon, !ribbon.isEmpty, !isVietsub {
            return ribbon.uppercased()
        }
        return "HD"
    }
}

// MARK: - Watch Progress

struct WatchProgress: Identifiable, Hashable, Codable, Sendable {
    var id: String { movie.url }
    let movie: Movie
    let currentTime: Double
    let duration: Double
    let progress: Double
    let updatedAt: TimeInterval

    var clampedProgress: Double {
        min(1.0, max(0.04, progress))
    }

    var remainingText: String {
        if duration <= 0 {
            let mins = Int(currentTime) / 60
            let secs = Int(currentTime) % 60
            return mins < 1 ? "Đã xem \(secs)s" : "Đã xem \(mins) phút"
        }
        let remaining = max(0, duration - currentTime)
        let remMinutes = Int((remaining / 60).rounded())
        if remMinutes < 1 {
            return "Còn < 1 phút"
        }
        if remMinutes >= 60 {
            let h = remMinutes / 60
            let m = remMinutes % 60
            return "Còn \(h)g \(m)p"
        }
        return "Còn \(remMinutes) phút"
    }
}

// MARK: - Pagination Results

struct CategoryPage: Sendable {
    let movies: [Movie]
    let page: Int
    let totalPages: Int
}

struct SearchPage: Sendable {
    let movies: [Movie]
    let page: Int
    let totalPages: Int
    let keyword: String
}

struct TagPage: Sendable {
    let movies: [Movie]
    let page: Int
    let totalPages: Int
    let tagSlug: String
    let actorName: String
}

// MARK: - Video & Detail

struct VideoVariant: Identifiable, Hashable, Codable, Sendable {
    var id: String { url }
    let resolution: String
    let bandwidth: Int
    let url: String

    var displayLabel: String {
        if resolution.contains("3840x2160") || resolution.localizedCaseInsensitiveContains("4k") || resolution.contains("2160") {
            return "4K (Ultra HD)"
        }
        if resolution.contains("1920x1080") || resolution.contains("1080") {
            return "1080p (Full HD)"
        }
        if resolution.contains("1280x720") || resolution.contains("720") {
            return "720p (HD)"
        }
        if resolution.contains("854x480") || resolution.contains("480") {
            return "480p (SD)"
        }
        return resolution.isEmpty ? "Tự động" : resolution
    }

    var shortTag: String {
        if resolution.contains("3840x2160") || resolution.contains("2160") || resolution.localizedCaseInsensitiveContains("4k") {
            return "4K"
        }
        if resolution.contains("1920x1080") || resolution.contains("1080") {
            return "1080P"
        }
        if resolution.contains("1280x720") || resolution.contains("720") {
            return "720P"
        }
        if resolution.contains("480") {
            return "480P"
        }
        return "HD"
    }

    var is4K: Bool {
        resolution.contains("3840x2160") || resolution.contains("2160") || resolution.localizedCaseInsensitiveContains("4k")
    }
}

struct VideoLinks: Hashable, Codable, Sendable {
    let master: String?
    let playlist: String?
    let variants: [VideoVariant]
}

struct NamedLink: Identifiable, Hashable, Codable, Sendable {
    var id: String { "\(name)|\(url ?? "")" }
    let name: String
    let url: String?
}

struct MovieDetail: Hashable, Codable, Sendable {
    let url: String
    let site: String
    let title: String
    let code: String?
    let shortDescription: String?
    let thumbnail: String?
    let fullDescription: String
    let categories: [NamedLink]
    let tags: [NamedLink]
    let views: String?
    let movieId: String?
    let video: VideoLinks
    let related: [Movie]

    var isVietsub: Bool {
        let lower = title.lowercased()
        return lower.contains("vietsub") || lower.contains("thuyết minh")
    }

    func toMovie() -> Movie {
        Movie(
            site: site,
            title: title,
            url: url,
            thumbnail: thumbnail,
            view: views,
            ribbon: isVietsub ? "VIETSUB" : nil,
            code: code
        )
    }
}

// MARK: - Trending Tag & Domain Detection

struct TrendingTag: Identifiable, Hashable, Codable, Sendable {
    var id: String { slug }
    let name: String
    let slug: String
    let url: String?
}

struct DomainCheckResult: Sendable {
    let success: Bool
    let latencyMs: Int
    let error: String?
}

enum DetectedDomainSource: String, Codable, Sendable {
    case search
    case candidate
}

struct DetectedDomain: Identifiable, Hashable, Sendable {
    var id: String { url }
    let url: String
    let extensionName: String
    let latencyMs: Int
    let source: DetectedDomainSource
}

struct AutoDetectResult: Sendable {
    let best: DetectedDomain?
    let allWorking: [DetectedDomain]
    let error: String?
}

// MARK: - Navigation & App State Enums

enum AppTab: Hashable {
    case home
    case explore
    case library
    case settings
    case search
}

struct MovieDestination: Hashable {
    let movie: Movie
    let transitionID: String
}

struct TagDestination: Hashable {
    let name: String
    let slug: String
}

enum AppearanceMode: String, CaseIterable, Identifiable, Codable {
    case dark
    case light
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dark: return "Tối"
        case .light: return "Sáng"
        case .system: return "Hệ thống"
        }
    }

    var subtitle: String {
        switch self {
        case .dark: return "OLED tiết kiệm pin"
        case .light: return "Độ sáng tự nhiên"
        case .system: return "Theo thiết bị"
        }
    }

    var symbolName: String {
        switch self {
        case .dark: return "moon.fill"
        case .light: return "sun.max.fill"
        case .system: return "iphone"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

// MARK: - Cinema Theme (Inspired by LoL Tracker RegionTheme)

struct CinemaTheme: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let bgHex: String
    let bgDeepHex: String
    let primaryHex: String
    let secondaryHex: String

    var bg: Color { Color(hex: bgHex) }
    var bgDeep: Color { Color(hex: bgDeepHex) }
    var primary: Color { Color(hex: primaryHex) }
    var secondary: Color { Color(hex: secondaryHex) }

    static let all: [CinemaTheme] = [
        CinemaTheme(
            id: "crimson",
            name: "Đỏ Điện Ảnh",
            subtitle: "Đỏ Apple TV · Hồng San Hô",
            bgHex: "14060A",
            bgDeepHex: "090305",
            primaryHex: "FF2D55",
            secondaryHex: "FF6482"
        ),
        CinemaTheme(
            id: "sapphire",
            name: "Lam Hoàng Gia",
            subtitle: "Xanh Điện Ảnh · Lam Thiên Thanh",
            bgHex: "060A16",
            bgDeepHex: "03060E",
            primaryHex: "0A84FF",
            secondaryHex: "64D2FF"
        ),
        CinemaTheme(
            id: "indigo",
            name: "Tím Tinh Tú",
            subtitle: "Chàm Hiện Đại · Tím Lavender",
            bgHex: "0B081E",
            bgDeepHex: "060412",
            primaryHex: "7C6BFF",
            secondaryHex: "BF5AF2"
        ),
        CinemaTheme(
            id: "espresso",
            name: "Nâu Cà Phê",
            subtitle: "Đồng Ấm · Hổ Phách Cổ Điển",
            bgHex: "110B07",
            bgDeepHex: "0A0604",
            primaryHex: "C87D55",
            secondaryHex: "F2C27B"
        ),
        CinemaTheme(
            id: "sakura",
            name: "Hồng Anh Đào",
            subtitle: "Hồng Ionia · Ngọc Bích Dịu",
            bgHex: "120810",
            bgDeepHex: "0A0409",
            primaryHex: "FF6B9E",
            secondaryHex: "76E0C2"
        ),
        CinemaTheme(
            id: "emerald",
            name: "Lục Bảo Đậm",
            subtitle: "Rừng Sâu · Ngọc Lam Mát",
            bgHex: "05120B",
            bgDeepHex: "030A06",
            primaryHex: "30D158",
            secondaryHex: "5AC8FA"
        ),
        CinemaTheme(
            id: "glacier",
            name: "Băng Bạch Tuyết",
            subtitle: "Lam Băng Giá · Bạc Tinh Khiết",
            bgHex: "060E14",
            bgDeepHex: "03080C",
            primaryHex: "5AC8FA",
            secondaryHex: "E5F4FF"
        ),
        CinemaTheme(
            id: "titanium",
            name: "Xám Titanium",
            subtitle: "Tối Giản · Bạc Titan Apple",
            bgHex: "0C0C0E",
            bgDeepHex: "070709",
            primaryHex: "8E8E93",
            secondaryHex: "D1D1D6"
        )
    ]

    static func theme(for id: String) -> CinemaTheme {
        all.first(where: { $0.id == id }) ?? all[0]
    }
}

// MARK: - Toast Banner

enum ToastTone: Equatable {
    case accent
    case success
    case warning
    case incognito
}

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let icon: String
    let tone: ToastTone
}

enum IncognitoEffectMode: Equatable {
    case activate
    case deactivate
}
