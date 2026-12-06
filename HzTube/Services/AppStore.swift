import Foundation
import Observation
import SwiftUI

@Observable
@MainActor
final class AppStore {
    // MARK: - UserDefaults Keys

    private enum Keys {
        static let favorites = "hztube_favorites"
        static let history = "hztube_history"
        static let continueWatching = "hztube_continue_watching"
        static let recentSearches = "hztube_recent_searches"
        static let trendingTags = "hztube_trending_tags"
        static let customDomain = "hztube_custom_domain"
        static let appearanceMode = "hztube_appearance_mode"
        static let themeId = "hztube_cinema_theme_id"
        static let privacyProtection = "hztube_privacy_protection"
        static let incognitoMode = "hztube_incognito_mode"
        static let hapticsEnabled = "hztube_haptics_enabled"
    }

    private let defaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    // MARK: - Navigation & Cross-Tab State

    var selectedTab: AppTab = .home
    var pendingSearchQuery: String?

    // MARK: - Persisted User Data

    var favorites: [Movie] = []
    var history: [Movie] = []
    var continueWatching: [WatchProgress] = []
    var recentSearches: [String] = []
    var savedTrendingTags: [TrendingTag] = []

    // MARK: - Theme & Appearance

    var appearanceMode: AppearanceMode = .dark
    var themeId: String = CinemaTheme.all[0].id
    var hapticsEnabled: Bool = true

    var theme: CinemaTheme {
        CinemaTheme.theme(for: themeId)
    }

    var accentColor: Color {
        theme.primary
    }

    // MARK: - Domain & Server Telemetry

    var currentBaseURL: String = JavHDzService.defaultBaseURL
    var lastPingResult: DomainCheckResult?

    // MARK: - Privacy, Incognito & Floating Toast

    var privacyProtection: Bool = true
    var isIncognito: Bool = false
    var incognitoEffect: IncognitoEffectMode?
    var toast: ToastMessage?

    private var toastDismissTask: Task<Void, Never>?

    // MARK: - Fast Lookup Caches

    private var favoriteURLSet: Set<String> = []
    private var progressByURL: [String: WatchProgress] = [:]

    // MARK: - Initialization

    init() {
        loadPersistedState()
    }

    private func loadPersistedState() {
        favorites = loadJSON([Movie].self, forKey: Keys.favorites) ?? []
        history = loadJSON([Movie].self, forKey: Keys.history) ?? []
        continueWatching = loadJSON([WatchProgress].self, forKey: Keys.continueWatching) ?? []
        recentSearches = loadJSON([String].self, forKey: Keys.recentSearches) ?? []
        savedTrendingTags = loadJSON([TrendingTag].self, forKey: Keys.trendingTags) ?? []

        if let rawMode = defaults.string(forKey: Keys.appearanceMode),
           let parsed = AppearanceMode(rawValue: rawMode) {
            appearanceMode = parsed
        } else {
            appearanceMode = .dark
        }

        if let savedTheme = defaults.string(forKey: Keys.themeId), !savedTheme.isEmpty {
            themeId = savedTheme
        }

        if defaults.object(forKey: Keys.hapticsEnabled) != nil {
            hapticsEnabled = defaults.bool(forKey: Keys.hapticsEnabled)
        } else {
            hapticsEnabled = true
        }
        HapticEngine.isEnabled = hapticsEnabled

        if defaults.object(forKey: Keys.privacyProtection) != nil {
            privacyProtection = defaults.bool(forKey: Keys.privacyProtection)
        } else {
            privacyProtection = true
        }

        isIncognito = defaults.bool(forKey: Keys.incognitoMode)

        if let savedDomain = defaults.string(forKey: Keys.customDomain), !savedDomain.isEmpty {
            currentBaseURL = savedDomain
            Task {
                await JavHDzService.shared.setBaseURL(savedDomain)
            }
        }

        rebuildLookupCaches()
    }

    private func rebuildLookupCaches() {
        favoriteURLSet = Set(favorites.map { Self.normalizeURL($0.url) })
        progressByURL = Dictionary(
            continueWatching.map { (Self.normalizeURL($0.movie.url), $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    // MARK: - Floating Liquid Glass Toast

    func showToast(_ text: String, icon: String = "checkmark.circle.fill", tone: ToastTone = .accent) {
        toastDismissTask?.cancel()
        toast = ToastMessage(text: text, icon: icon, tone: tone)
        toastDismissTask = Task {
            try? await Task.sleep(for: .seconds(2.4))
            if !Task.isCancelled {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    toast = nil
                }
            }
        }
    }

    // MARK: - Appearance & Theme Actions

    func setAppearanceMode(_ mode: AppearanceMode) {
        appearanceMode = mode
        defaults.set(mode.rawValue, forKey: Keys.appearanceMode)
        HapticEngine.selection()
    }

    func setThemeId(_ id: String) {
        themeId = id
        defaults.set(id, forKey: Keys.themeId)
        HapticEngine.selection()
    }

    func setHapticsEnabled(_ enabled: Bool) {
        hapticsEnabled = enabled
        HapticEngine.isEnabled = enabled
        defaults.set(enabled, forKey: Keys.hapticsEnabled)
        if enabled { HapticEngine.selection() }
    }

    // MARK: - Privacy & Incognito Actions

    func setPrivacyProtection(_ enabled: Bool) {
        privacyProtection = enabled
        defaults.set(enabled, forKey: Keys.privacyProtection)
        HapticEngine.selection()
    }

    func setIncognito(_ enabled: Bool) {
        guard isIncognito != enabled else { return }
        isIncognito = enabled
        defaults.set(enabled, forKey: Keys.incognitoMode)
        incognitoEffect = enabled ? .activate : .deactivate
        HapticEngine.impact(enabled ? .heavy : .medium)
    }

    func toggleIncognito() {
        setIncognito(!isIncognito)
    }

    func dismissIncognitoEffect() {
        incognitoEffect = nil
    }

    // MARK: - Domain Management

    func applyCustomDomain(_ url: String) {
        let cleaned = url.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
        guard !cleaned.isEmpty else { return }
        currentBaseURL = cleaned
        defaults.set(cleaned, forKey: Keys.customDomain)
        Task {
            await JavHDzService.shared.setBaseURL(cleaned)
        }
    }

    func resetDefaultDomain() {
        currentBaseURL = JavHDzService.defaultBaseURL
        defaults.removeObject(forKey: Keys.customDomain)
        Task {
            await JavHDzService.shared.setBaseURL(JavHDzService.defaultBaseURL)
        }
    }

    var currentDomainExtension: String {
        if let range = currentBaseURL.range(of: #"javhdz\.([a-z0-9]+)"#, options: [.regularExpression, .caseInsensitive]) {
            let matched = String(currentBaseURL[range])
            return matched.components(separatedBy: ".").last ?? "la"
        }
        return "la"
    }

    var currentDomainHost: String {
        URL(string: currentBaseURL)?.host ?? currentBaseURL
    }

    // MARK: - Favorites

    func isFavorite(_ movieURL: String) -> Bool {
        favoriteURLSet.contains(Self.normalizeURL(movieURL))
    }

    @discardableResult
    func toggleFavorite(_ movie: Movie, silent: Bool = false) -> Bool {
        let norm = Self.normalizeURL(movie.url)
        let exists = favoriteURLSet.contains(norm)
        if exists {
            favorites.removeAll { Self.normalizeURL($0.url) == norm }
        } else {
            favorites.insert(movie, at: 0)
        }
        saveJSON(favorites, forKey: Keys.favorites)
        rebuildLookupCaches()
        HapticEngine.notification(.success)
        if !silent {
            showToast(
                exists ? "Đã bỏ khỏi Yêu thích" : "Đã lưu vào Yêu thích",
                icon: exists ? "heart.slash.fill" : "heart.fill",
                tone: exists ? .warning : .accent
            )
        }
        return !exists
    }

    func clearFavorites() {
        favorites = []
        defaults.removeObject(forKey: Keys.favorites)
        rebuildLookupCaches()
        HapticEngine.notification(.success)
        showToast("Đã xóa danh sách yêu thích", icon: "trash.fill", tone: .warning)
    }

    // MARK: - History

    func addToHistory(_ movie: Movie) {
        guard !isIncognito else { return }
        let norm = Self.normalizeURL(movie.url)
        history.removeAll { Self.normalizeURL($0.url) == norm }
        history.insert(movie, at: 0)
        if history.count > 50 {
            history = Array(history.prefix(50))
        }
        saveJSON(history, forKey: Keys.history)
    }

    func removeFromHistory(movieURL: String) {
        let norm = Self.normalizeURL(movieURL)
        history.removeAll { Self.normalizeURL($0.url) == norm }
        saveJSON(history, forKey: Keys.history)
        HapticEngine.selection()
    }

    func clearHistory() {
        history = []
        defaults.removeObject(forKey: Keys.history)
        HapticEngine.notification(.success)
        showToast("Đã xóa lịch sử xem", icon: "trash.fill", tone: .warning)
    }

    // MARK: - Continue Watching

    func watchProgress(for movieURL: String) -> WatchProgress? {
        progressByURL[Self.normalizeURL(movieURL)]
    }

    func saveWatchProgress(movie: Movie, currentTime: Double, duration: Double) {
        guard !isIncognito else { return }
        guard currentTime >= 2 else { return }

        let norm = Self.normalizeURL(movie.url)
        continueWatching.removeAll { Self.normalizeURL($0.movie.url) == norm }

        if duration > 0 && (currentTime / duration) >= 0.95 {
            saveJSON(continueWatching, forKey: Keys.continueWatching)
            rebuildLookupCaches()
            return
        }

        let ratio = duration > 0 ? min(1.0, max(0.04, currentTime / duration)) : 0.05
        let item = WatchProgress(
            movie: movie,
            currentTime: floor(currentTime),
            duration: max(0, floor(duration)),
            progress: ratio,
            updatedAt: Date().timeIntervalSince1970
        )

        continueWatching.insert(item, at: 0)
        if continueWatching.count > 50 {
            continueWatching = Array(continueWatching.prefix(50))
        }
        saveJSON(continueWatching, forKey: Keys.continueWatching)
        rebuildLookupCaches()
    }

    func removeContinueWatching(movieURL: String) {
        let norm = Self.normalizeURL(movieURL)
        continueWatching.removeAll { Self.normalizeURL($0.movie.url) == norm }
        saveJSON(continueWatching, forKey: Keys.continueWatching)
        rebuildLookupCaches()
        HapticEngine.selection()
    }

    func clearContinueWatching() {
        continueWatching = []
        defaults.removeObject(forKey: Keys.continueWatching)
        rebuildLookupCaches()
        HapticEngine.notification(.success)
        showToast("Đã xóa danh sách tiếp tục xem", icon: "trash.fill", tone: .warning)
    }

    // MARK: - Recent Searches & Trending Tags

    func addRecentSearch(_ query: String) {
        guard !isIncognito else { return }
        let cleaned = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        recentSearches.removeAll { $0.lowercased() == cleaned.lowercased() }
        recentSearches.insert(cleaned, at: 0)
        if recentSearches.count > 10 {
            recentSearches = Array(recentSearches.prefix(10))
        }
        saveJSON(recentSearches, forKey: Keys.recentSearches)
    }

    func removeRecentSearch(_ query: String) {
        recentSearches.removeAll { $0.lowercased() == query.lowercased() }
        saveJSON(recentSearches, forKey: Keys.recentSearches)
    }

    func clearRecentSearches() {
        recentSearches = []
        defaults.removeObject(forKey: Keys.recentSearches)
        HapticEngine.impact(.light)
    }

    func saveTrendingTags(_ tags: [TrendingTag]) {
        guard !tags.isEmpty else { return }
        savedTrendingTags = tags
        saveJSON(tags, forKey: Keys.trendingTags)
    }

    func openSearch(with query: String) {
        pendingSearchQuery = query
        selectedTab = .search
    }

    // MARK: - Helpers

    static func normalizeURL(_ url: String) -> String {
        url.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
            .lowercased()
    }

    private func saveJSON<T: Encodable>(_ value: T, forKey key: String) {
        if let data = try? encoder.encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private func loadJSON<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? decoder.decode(type, from: data)
    }
}
