import Foundation
import SwiftSoup

// MARK: - Random Movies Response

private struct RandomMoviesResponse: Decodable {
    let movies: String?
    let total: Int?
}

// MARK: - JavHDz Crawler & Stream Extractor Service

actor JavHDzService {
    static let shared = JavHDzService()
    static let siteID = "javhdz"
    static let defaultBaseURL = "https://javhdz.la"
    static let userAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36"

    private var baseURL: String = {
        if let saved = UserDefaults.standard.string(forKey: "hztube_custom_domain")?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/+$", with: "", options: .regularExpression),
           !saved.isEmpty {
            return saved
        }
        return JavHDzService.defaultBaseURL
    }()
    private var cachedTrendingTags: (tags: [TrendingTag], timestamp: Date)?

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        config.waitsForConnectivity = false
        config.httpShouldSetCookies = true
        config.httpMaximumConnectionsPerHost = 6
        return URLSession(configuration: config)
    }()

    // MARK: - Base URL Management

    func setBaseURL(_ url: String) {
        let cleaned = url.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
        guard !cleaned.isEmpty else { return }
        baseURL = cleaned
    }

    func getBaseURL() -> String {
        baseURL
    }

    // MARK: - Domain Health & Auto-Detect

    func quickFallbackDomain(excluding current: String) async -> DetectedDomain? {
        let normalizedCurrent = current
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
            .lowercased()
        let exts = ["la", "vip", "net", "com", "today", "tv", "cc"]
        let candidates = exts
            .map { "https://javhdz.\($0)" }
            .filter { $0 != normalizedCurrent }

        var working: [DetectedDomain] = []
        await withTaskGroup(of: DetectedDomain?.self) { group in
            for urlString in candidates {
                group.addTask { [self] in
                    let ping = await self.checkDomain(urlString, timeout: 4.5)
                    guard ping.success else { return nil }
                    let ext = Self.firstCapture(pattern: #"javhdz\.([a-z0-9]+)"#, in: urlString) ?? ""
                    return DetectedDomain(
                        url: urlString,
                        extensionName: ext,
                        latencyMs: ping.latencyMs,
                        source: .candidate
                    )
                }
            }
            for await item in group {
                if let item {
                    working.append(item)
                }
            }
        }
        working.sort { $0.latencyMs < $1.latencyMs }
        return working.first
    }

    func checkDomain(_ urlString: String, timeout: TimeInterval = 8) async -> DomainCheckResult {
        let start = Date()
        let cleanUrl = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
        guard let url = URL(string: "\(cleanUrl)/video/") else {
            return DomainCheckResult(success: false, latencyMs: 0, error: "URL không hợp lệ")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("\(cleanUrl)/", forHTTPHeaderField: "Referer")

        do {
            let (_, response) = try await session.data(for: request)
            let elapsed = Int(Date().timeIntervalSince(start) * 1000)
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 200 {
                    return DomainCheckResult(success: true, latencyMs: elapsed, error: nil)
                }
                return DomainCheckResult(success: false, latencyMs: elapsed, error: "HTTP \(http.statusCode)")
            }
            return DomainCheckResult(success: false, latencyMs: elapsed, error: "Phản hồi không hợp lệ")
        } catch let urlError as URLError where urlError.code == .timedOut {
            let elapsed = Int(Date().timeIntervalSince(start) * 1000)
            return DomainCheckResult(success: false, latencyMs: elapsed, error: "Hết thời gian chờ (Timeout)")
        } catch {
            let elapsed = Int(Date().timeIntervalSince(start) * 1000)
            return DomainCheckResult(success: false, latencyMs: elapsed, error: error.localizedDescription)
        }
    }

    func smartAutoDetectDomain() async -> AutoDetectResult {
        var discoveredURLs = Set<String>()
        let searchEngines = [
            "https://www.bing.com/search?q=javhdz",
            "https://www.google.com/search?q=javhdz"
        ]

        for engineURLString in searchEngines {
            guard let engineURL = URL(string: engineURLString) else { continue }
            var req = URLRequest(url: engineURL)
            req.timeoutInterval = 5
            req.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

            if let (data, _) = try? await session.data(for: req),
               let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
                let matches = Self.allMatches(
                    pattern: #"https?://(?:www\.)?javhdz\.[a-z0-9]+"#,
                    in: html
                )
                for match in matches {
                    let clean = match
                        .replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
                        .lowercased()
                    discoveredURLs.insert(clean)
                }
            }
        }

        let popularExts = ["la", "vip", "net", "com", "today", "tv", "cc", "top", "pro", "me"]
        var candidates: [(url: String, source: DetectedDomainSource)] = discoveredURLs.map {
            (url: $0, source: .search)
        }

        for ext in popularExts {
            let candURL = "https://javhdz.\(ext)"
            if !discoveredURLs.contains(candURL) {
                candidates.append((url: candURL, source: .candidate))
            }
        }

        var working: [DetectedDomain] = []
        await withTaskGroup(of: DetectedDomain?.self) { group in
            for candidate in candidates {
                group.addTask { [self] in
                    let ping = await self.checkDomain(candidate.url)
                    guard ping.success else { return nil }
                    let ext = Self.firstCapture(pattern: #"javhdz\.([a-z0-9]+)"#, in: candidate.url) ?? ""
                    return DetectedDomain(
                        url: candidate.url,
                        extensionName: ext,
                        latencyMs: ping.latencyMs,
                        source: candidate.source
                    )
                }
            }

            for await result in group {
                if let result {
                    working.append(result)
                }
            }
        }

        working.sort { $0.latencyMs < $1.latencyMs }

        return AutoDetectResult(
            best: working.first,
            allWorking: working,
            error: working.isEmpty ? "Không tìm thấy tên miền nào phản hồi" : nil
        )
    }

    // MARK: - Crawling Endpoints

    func crawlCategory(path: String, page: Int = 1) async throws -> CategoryPage {
        let base = path.replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
        let target = page <= 1 ? "\(base)/" : "\(base)/page/\(page)/"
        let fullURL = target.hasPrefix("http") ? target : "\(baseURL)\(target)"
        let html = try await fetchHTML(from: fullURL)
        let doc = try SwiftSoup.parse(html)

        return CategoryPage(
            movies: parseMovieList(doc),
            page: page,
            totalPages: detectTotalPages(doc, currentPage: page)
        )
    }

    func searchMovies(keyword: String, page: Int = 1) async throws -> SearchPage {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        let slug = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trimmed
        let base = "\(baseURL)/search/\(slug)"
        let targetURL = page <= 1 ? "\(base)/" : "\(base)/page/\(page)/"
        let html = try await fetchHTML(from: targetURL)
        let doc = try SwiftSoup.parse(html)

        return SearchPage(
            movies: parseMovieList(doc),
            page: page,
            totalPages: detectTotalPages(doc, currentPage: page),
            keyword: trimmed
        )
    }

    func crawlTag(tagSlug: String, page: Int = 1) async throws -> TagPage {
        let trimmed = tagSlug.trimmingCharacters(in: .whitespacesAndNewlines)
        let decoded = trimmed.removingPercentEncoding ?? trimmed
        let plusJoined = decoded.replacingOccurrences(of: #"\s+"#, with: "+", options: .regularExpression)
        let encoded = plusJoined.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? plusJoined
        let base = "\(baseURL)/tag/\(encoded)"
        let targetURL = page <= 1 ? "\(base)/" : "\(base)/page/\(page)/"

        let html = try await fetchHTML(from: targetURL)
        let doc = try SwiftSoup.parse(html)

        let headerText = (try? doc.select("h2.header-list-index").first()?.text())?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let actorName = (headerText?.isEmpty == false ? headerText! : decoded.replacingOccurrences(of: "+", with: " "))

        return TagPage(
            movies: parseMovieList(doc),
            page: page,
            totalPages: detectTotalPages(doc, currentPage: page),
            tagSlug: tagSlug,
            actorName: actorName
        )
    }

    func getMovieDetail(movieURL: String, quality: String = "best") async throws -> MovieDetail {
        let fullURL = movieURL.hasPrefix("http") ? movieURL : "\(baseURL)\(movieURL)"
        let html = try await fetchHTML(from: fullURL)
        let doc = try SwiftSoup.parse(html)

        let h1Title = (try? doc.select("h1.header-title").first()?.text())?.trimmingCharacters(in: .whitespacesAndNewlines)
        let ogTitle = (try? doc.select(#"meta[property="og:title"]"#).first()?.attr("content"))?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (h1Title?.isEmpty == false ? h1Title! : (ogTitle ?? ""))

        let ogDesc = (try? doc.select(#"meta[property="og:description"]"#).first()?.attr("content")) ?? ""
        let codeFromDesc = Self.firstCapture(pattern: #"\[([A-Z]+-\d+|[A-Z]+\d+)\]"#, in: ogDesc)
        let codeFromTitle = Self.firstCapture(pattern: #"([A-Z]{2,6}[-_ ]?\d{2,5})"#, in: title)
        let code = (codeFromDesc ?? codeFromTitle)?.uppercased()

        let ogImage = try? doc.select(#"meta[property="og:image"]"#).first()?.attr("content")
        let thumbnail = absoluteURL(ogImage)

        var fullDescription = ogDesc
        if let descNode = try? doc.select("article#film-content-wrapper, .block-movie-content").first(),
           let innerHTML = try? descNode.html(),
           let cloneDoc = try? SwiftSoup.parseBodyFragment(innerHTML) {
            if let unwanted = try? cloneDoc.select(#"img, script, style, .ads, [class*="ads"], .category, .blog_tag"#) {
                for el in unwanted.array() {
                    try? el.remove()
                }
            }
            if let cleaned = try? cloneDoc.text()
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !cleaned.isEmpty {
                fullDescription = cleaned
            }
        }

        var categories: [NamedLink] = []
        if let catNodes = try? doc.select(".category a").array() {
            for el in catNodes {
                let name = (try? el.text())?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !name.isEmpty {
                    let href = try? el.attr("href")
                    categories.append(NamedLink(name: name, url: absoluteURL(href)))
                }
            }
        }

        var tags: [NamedLink] = []
        var seenTags = Set<String>()
        if let tagNodes = try? doc.select(".blog_tag .tag-link, .tags a, .blog_tag a").array() {
            for el in tagNodes {
                var name = (try? el.text())?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if name.hasPrefix("#") {
                    name.removeFirst()
                }
                let key = name.lowercased()
                if !name.isEmpty && !seenTags.contains(key) {
                    seenTags.insert(key)
                    let href = try? el.attr("href")
                    tags.append(NamedLink(name: name, url: absoluteURL(href)))
                }
            }
        }

        let movieIdRaw = try? doc.select("#video").first()?.attr("data-id")
        let movieId = (movieIdRaw?.isEmpty == false) ? movieIdRaw : nil

        let master = extractMasterFromHTML(html)
        let videoLinks: VideoLinks
        if let master {
            let variants = await parseMasterPlaylist(masterURL: master)
            if variants.isEmpty {
                videoLinks = VideoLinks(master: master, playlist: master, variants: [])
            } else {
                let picked = pickVariant(variants, quality: quality)
                videoLinks = VideoLinks(master: master, playlist: picked.url, variants: variants)
            }
        } else {
            videoLinks = VideoLinks(master: nil, playlist: nil, variants: [])
        }

        let related = parseMovieList(doc)
        let shortDesc = ogDesc.isEmpty ? nil : String(ogDesc.prefix(500))

        return MovieDetail(
            url: fullURL,
            site: Self.siteID,
            title: title,
            code: code,
            shortDescription: shortDesc,
            thumbnail: thumbnail,
            fullDescription: fullDescription,
            categories: categories,
            tags: tags,
            views: nil,
            movieId: movieId,
            video: videoLinks,
            related: related
        )
    }

    func getRandomMovies() async -> [Movie] {
        guard let url = URL(string: "\(baseURL)/rand") else { return [] }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("\(baseURL)/", forHTTPHeaderField: "Referer")
        request.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data()

        do {
            let (data, _) = try await session.data(for: request)
            let decoded = try JSONDecoder().decode(RandomMoviesResponse.self, from: data)
            guard let moviesHTML = decoded.movies, !moviesHTML.isEmpty else { return [] }
            let doc = try SwiftSoup.parseBodyFragment(moviesHTML)
            return parseMovieList(doc)
        } catch {
            return []
        }
    }

    func getTrendingTags(forceRefresh: Bool = false, fallbackSaved: [TrendingTag] = []) async -> [TrendingTag] {
        if !forceRefresh,
           let cached = cachedTrendingTags,
           Date().timeIntervalSince(cached.timestamp) < 600,
           !cached.tags.isEmpty {
            return cached.tags
        }

        // 1. Try homepage
        if let html = try? await fetchHTML(from: "\(baseURL)/"),
           let doc = try? SwiftSoup.parse(html) {
            let tags = parseTrendingTags(doc)
            if !tags.isEmpty {
                cachedTrendingTags = (tags, Date())
                return tags
            }
        }

        // 2. Fallback to /video/
        if let html = try? await fetchHTML(from: "\(baseURL)/video/"),
           let doc = try? SwiftSoup.parse(html) {
            let tags = parseTrendingTags(doc)
            if !tags.isEmpty {
                cachedTrendingTags = (tags, Date())
                return tags
            }
        }

        // 3. Memory cache fallback
        if let cached = cachedTrendingTags, !cached.tags.isEmpty {
            return cached.tags
        }

        // 4. Persisted offline fallback
        if !fallbackSaved.isEmpty {
            cachedTrendingTags = (fallbackSaved, Date())
            return fallbackSaved
        }

        return []
    }

    // MARK: - Private Networking & Parsing Helpers

    private func fetchHTML(from urlString: String, maxAttempts: Int = 3) async throws -> String {
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        var lastError: Error = URLError(.unknown)

        for attempt in 1...max(1, maxAttempts) {
            try Task.checkCancellation()

            var request = URLRequest(url: url)
            request.timeoutInterval = attempt == 1 ? 8 : 10
            request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
            request.setValue("\(baseURL)/", forHTTPHeaderField: "Referer")

            do {
                let (data, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse, !(200...399).contains(http.statusCode) {
                    throw URLError(.badServerResponse)
                }
                if let utf8 = String(data: data, encoding: .utf8) {
                    return utf8
                }
                if let latin = String(data: data, encoding: .isoLatin1) {
                    return latin
                }
                throw URLError(.cannotDecodeContentData)
            } catch is CancellationError {
                throw CancellationError()
            } catch let urlError as URLError where urlError.code == .cancelled {
                throw urlError
            } catch {
                lastError = error
                guard attempt < maxAttempts else { break }
                try? await Task.sleep(for: .milliseconds(450 * attempt))
            }
        }

        throw lastError
    }

    private func absoluteURL(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return trimmed
        }
        if trimmed.hasPrefix("//") {
            return "https:\(trimmed)"
        }
        guard let base = URL(string: baseURL),
              let resolved = URL(string: trimmed, relativeTo: base)?.absoluteURL else {
            return trimmed
        }
        return resolved.absoluteString
    }

    private func detectTotalPages(_ doc: Document, currentPage: Int) -> Int {
        var maxPage = currentPage
        guard let elements = try? doc.select(".page-numbers").array() else {
            return maxPage
        }
        for el in elements {
            if let href = try? el.attr("href"),
               let match = Self.firstCapture(pattern: #"/page/(\d+)"#, in: href),
               let pageNum = Int(match) {
                maxPage = max(maxPage, pageNum)
                continue
            }
            if let txt = try? el.text().trimmingCharacters(in: .whitespacesAndNewlines),
               let pageNum = Int(txt) {
                maxPage = max(maxPage, pageNum)
            }
        }
        return maxPage
    }

    private func parseMovieList(_ doc: Document) -> [Movie] {
        var movies: [Movie] = []
        var seen = Set<String>()

        let selector = ".movie-item, .last-film-box li a.movie-item, .movie-carousel-top-item a, a.movie-item"
        guard let items = try? doc.select(selector).array() else {
            return movies
        }

        for item in items {
            let parent = item.parent()
            let link: Element? = item.tagName().lowercased() == "a"
                ? item
                : (try? item.select("a").first())
            guard let link else { continue }

            guard let href = try? link.attr("href"), !href.isEmpty,
                  let full = absoluteURL(href),
                  !seen.contains(full) else { continue }

            let attrTitle = (try? link.attr("title"))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let textTitle = (try? link.text())?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let title = attrTitle.isEmpty ? textTitle : attrTitle

            let imgInLink = try? link.select("img").first()
            let imgInParent = try? parent?.select("img").first()
            let img = imgInLink ?? imgInParent
            let srcRaw = (try? img?.attr("src")) ?? ""
            let dataSrcRaw = (try? img?.attr("data-src")) ?? ""
            let thumb = absoluteURL(srcRaw.isEmpty ? dataSrcRaw : srcRaw)

            let viewInLink = (try? link.select(".ribbon-viewed").first()?.text())?.trimmingCharacters(in: .whitespacesAndNewlines)
            let viewInParent = (try? parent?.select(".ribbon-viewed, .list-top-movie-item-view").first()?.text())?.trimmingCharacters(in: .whitespacesAndNewlines)
            let view: String? = {
                if let v = viewInLink, !v.isEmpty { return v }
                if let v = viewInParent, !v.isEmpty { return v }
                return nil
            }()

            let ribbonRaw = (try? link.select(".ribbon-sub").first()?.text())?.trimmingCharacters(in: .whitespacesAndNewlines)
            let ribbon = (ribbonRaw?.isEmpty == false) ? ribbonRaw : nil

            let code = Self.firstCapture(pattern: #"([A-Z]{2,6}[-_ ]?\d{2,5})"#, in: title)?.uppercased()

            seen.insert(full)
            movies.append(
                Movie(
                    site: Self.siteID,
                    title: title,
                    url: full,
                    thumbnail: thumb,
                    view: view,
                    ribbon: ribbon,
                    code: code
                )
            )
        }

        return movies
    }

    private func parseTrendingTags(_ doc: Document) -> [TrendingTag] {
        let boxes = (try? doc.select("div.right-box-tag, div.tag-box, div.box-tags").array()) ?? []
        let linkElements: [Element]
        if !boxes.isEmpty {
            linkElements = boxes.flatMap { (try? $0.select("a.tag-link, a").array()) ?? [] }
        } else {
            linkElements = (try? doc.select(".right-box-tag a, .tag-box a, a.tag-link").array()) ?? []
        }

        var seen = Set<String>()
        var tags: [TrendingTag] = []

        for el in linkElements {
            let textVal = (try? el.text())?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let titleVal = (try? el.attr("title"))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let rawName = textVal.isEmpty ? titleVal : textVal
            guard rawName.count >= 2 else { continue }

            let href = (try? el.attr("href")) ?? ""
            var slug = rawName.replacingOccurrences(of: #"\s+"#, with: "+", options: .regularExpression)
            if let captured = Self.firstCapture(pattern: #"/tag/([^/]+)"#, in: href) {
                slug = captured.removingPercentEncoding ?? captured
            }

            let key = rawName.lowercased()
            if !seen.contains(key) {
                seen.insert(key)
                tags.append(
                    TrendingTag(
                        name: rawName,
                        slug: slug,
                        url: href.isEmpty ? nil : absoluteURL(href)
                    )
                )
            }
        }

        return tags
    }

    private func extractMasterFromHTML(_ html: String) -> String? {
        if let b64 = Self.firstCapture(pattern: #"file\s*:\s*window\.atob\(\s*["']([^"']+)["']\s*\)"#, in: html),
           let decoded = Self.decodeBase64(b64),
           !decoded.isEmpty {
            return decoded
        }

        if let direct = Self.firstCapture(pattern: #"(?:source|file)\s*:\s*["'](https?://[^"']+\.m3u8[^"']*)["']"#, in: html),
           !direct.isEmpty {
            return direct
        }

        return nil
    }

    private func parseMasterPlaylist(masterURL: String) async -> [VideoVariant] {
        guard let text = try? await fetchHTML(from: masterURL) else {
            return [VideoVariant(resolution: "Auto", bandwidth: 0, url: masterURL)]
        }

        if !text.contains("#EXT-X-STREAM-INF") {
            let height = Self.firstCapture(pattern: #"-(\d{3,4})\.m3u8(?:\?|$)"#, in: masterURL)
            let resolution = height.map { "?x\($0)" } ?? "Auto"
            return [VideoVariant(resolution: resolution, bandwidth: 0, url: masterURL)]
        }

        var variants: [VideoVariant] = []
        let lines = text.components(separatedBy: .newlines)
        let baseMaster = URL(string: masterURL)

        for i in 0..<lines.count {
            let line = lines[i]
            guard line.hasPrefix("#EXT-X-STREAM-INF") else { continue }
            let bwStr = Self.firstCapture(pattern: #"BANDWIDTH=(\d+)"#, in: line)
            let resStr = Self.firstCapture(pattern: #"RESOLUTION=(\d+x\d+)"#, in: line)

            for j in (i + 1)..<lines.count {
                let next = lines[j].trimmingCharacters(in: .whitespacesAndNewlines)
                if !next.isEmpty && !next.hasPrefix("#") {
                    let resolvedURL = URL(string: next, relativeTo: baseMaster)?.absoluteURL.absoluteString ?? next
                    variants.append(
                        VideoVariant(
                            resolution: resStr ?? "Auto",
                            bandwidth: Int(bwStr ?? "") ?? 0,
                            url: resolvedURL
                        )
                    )
                    break
                }
            }
        }

        return variants.isEmpty ? [VideoVariant(resolution: "Auto", bandwidth: 0, url: masterURL)] : variants
    }

    private func pickVariant(_ variants: [VideoVariant], quality: String) -> VideoVariant {
        guard !variants.isEmpty else {
            return VideoVariant(resolution: "Auto", bandwidth: 0, url: "")
        }
        if quality == "worst" {
            return variants.min(by: { $0.bandwidth < $1.bandwidth }) ?? variants[0]
        }
        if quality == "best" {
            return variants.max(by: { $0.bandwidth < $1.bandwidth }) ?? variants[0]
        }
        return variants.first(where: { $0.resolution.hasSuffix("x\(quality)") })
            ?? variants.max(by: { $0.bandwidth < $1.bandwidth })
            ?? variants[0]
    }

    // MARK: - Regex & Base64 Utilities

    private static func firstCapture(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              match.numberOfRanges > 1,
              let captureRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[captureRange])
    }

    private static func allMatches(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return []
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, options: [], range: range).compactMap { match in
            guard let r = Range(match.range, in: text) else { return nil }
            return String(text[r])
        }
    }

    private static func decodeBase64(_ input: String) -> String? {
        var cleaned = input
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = cleaned.count % 4
        if remainder > 0 {
            cleaned += String(repeating: "=", count: 4 - remainder)
        }
        guard let data = Data(base64Encoded: cleaned, options: .ignoreUnknownCharacters) else {
            return nil
        }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1)
    }
}
