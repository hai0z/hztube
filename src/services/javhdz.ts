import axios, { AxiosInstance } from "axios";
import { HTMLElement, parse } from "node-html-parser";
import { StorageService } from "./storage";
import type {
  CategoryPage,
  Movie,
  MovieDetail,
  SearchPage,
  SiteAdapter,
  SiteCategory,
  TagPage,
  TrendingTag,
  Variant,
  VideoLinks,
} from "./types";

const SITE_ID = "javhdz";
export const DEFAULT_BASE = "https://javhdz.la";

export async function checkDomain(
  url: string,
): Promise<{ success: boolean; latencyMs: number; error?: string }> {
  const start = Date.now();
  try {
    const cleanUrl = url.replace(/\/+$/, "");
    const res = await axios.get(`${cleanUrl}/video/`, {
      timeout: 8000,
      headers: {
        "User-Agent":
          "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36",
        Referer: `${cleanUrl}/`,
      },
    });
    if (res.status === 200) {
      return { success: true, latencyMs: Date.now() - start };
    }
    return {
      success: false,
      latencyMs: Date.now() - start,
      error: `HTTP ${res.status}`,
    };
  } catch (err: any) {
    return {
      success: false,
      latencyMs: Date.now() - start,
      error:
        err.code === "ECONNABORTED"
          ? "Hết thời gian chờ (Timeout)"
          : err.message || "Không thể kết nối",
    };
  }
}

export interface DetectedDomain {
  url: string;
  extension: string;
  latencyMs: number;
  source: "search" | "candidate";
}

export async function smartAutoDetectDomain(): Promise<{
  best: DetectedDomain | null;
  allWorking: DetectedDomain[];
  error?: string;
}> {
  const discoveredUrls = new Set<string>();

  // 1. Tìm kiếm trên Bing cho từ khóa "javhdz"
  try {
    const bingRes = await axios.get("https://www.bing.com/search?q=javhdz", {
      timeout: 5000,
      headers: {
        "User-Agent":
          "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36",
      },
    });
    const matches =
      bingRes.data.match(/https?:\/\/(?:www\.)?javhdz\.[a-z0-9]+/gi) || [];
    for (const m of matches) {
      discoveredUrls.add(m.replace(/\/+$/, "").toLowerCase());
    }
  } catch {
    // Ignore
  }

  // 2. Tìm kiếm trên Google cho từ khóa "javhdz"
  try {
    const googleRes = await axios.get(
      "https://www.google.com/search?q=javhdz",
      {
        timeout: 5000,
        headers: {
          "User-Agent":
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36",
        },
      },
    );
    const matches =
      googleRes.data.match(/https?:\/\/(?:www\.)?javhdz\.[a-z0-9]+/gi) || [];
    for (const m of matches) {
      discoveredUrls.add(m.replace(/\/+$/, "").toLowerCase());
    }
  } catch {
    // Ignore
  }

  // 3. Danh sách đuôi phổ biến dự phòng
  const popularExts = [
    "la",
    "vip",
    "net",
    "com",
    "today",
    "tv",
    "cc",
    "top",
    "pro",
    "me",
  ];
  const candidates: { url: string; source: "search" | "candidate" }[] = [];

  for (const url of discoveredUrls) {
    candidates.push({ url, source: "search" });
  }

  for (const ext of popularExts) {
    const candUrl = `https://javhdz.${ext}`;
    if (!discoveredUrls.has(candUrl)) {
      candidates.push({ url: candUrl, source: "candidate" });
    }
  }

  // 4. Đo độ trễ song song để tìm máy chủ hoạt động tốt nhất
  const pingResults = await Promise.all(
    candidates.map(async (item) => {
      const ping = await checkDomain(item.url);
      if (ping.success) {
        const extMatch = item.url.match(/javhdz\.([a-z0-9]+)/i);
        return {
          url: item.url,
          extension: extMatch ? extMatch[1] : "",
          latencyMs: ping.latencyMs,
          source: item.source,
        };
      }
      return null;
    }),
  );

  const working = pingResults.filter((r): r is DetectedDomain => r !== null);
  working.sort((a, b) => a.latencyMs - b.latencyMs);

  return {
    best: working[0] || null,
    allWorking: working,
    error:
      working.length === 0 ? "Không tìm thấy tên miền nào phản hồi" : undefined,
  };
}

const CATEGORIES: SiteCategory[] = [
  { slug: "video", label: "Mới nhất", path: "/video/" },
  { slug: "trending", label: "Thịnh hành", path: "/trending/" },
  {
    slug: "censored",
    label: "Có che (Censored)",
    path: "/category/censored-2/",
  },
  {
    slug: "uncensored",
    label: "Không che (Uncensored)",
    path: "/category/uncensored-3/",
  },
  { slug: "beauty", label: "Gái xinh (Beauty)", path: "/category/beauty-4/" },
];

let BASE_URL = DEFAULT_BASE;

// eslint-disable-next-line import/no-named-as-default-member
const client: AxiosInstance = axios.create({
  timeout: 15000,
  headers: {
    "User-Agent":
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36",
  },
});

function setBase(url: string) {
  BASE_URL = url.replace(/\/$/, "");
  client.defaults.baseURL = BASE_URL;
  client.defaults.headers.common["Referer"] = `${BASE_URL}/`;
}

setBase(BASE_URL);

function absolute(url: string | undefined | null): string | null {
  if (!url) return null;
  if (url.startsWith("http")) return url;
  try {
    return new URL(url, BASE_URL).toString();
  } catch {
    return url;
  }
}

function pageUrl(categoryUrl: string, page: number): string {
  const base = categoryUrl.replace(/\/$/, "");
  return page <= 1 ? base : `${base}/page/${page}/`;
}

function detectTotalPages(root: HTMLElement, currentPage = 1): number {
  let max = currentPage;
  const elements = root.querySelectorAll(".page-numbers");
  for (const el of elements) {
    const href = el.getAttribute("href") || "";
    const m = href.match(/\/page\/(\d+)/);
    if (m) {
      max = Math.max(max, parseInt(m[1], 10));
      continue;
    }
    const txt = el.text.trim();
    if (/^\d+$/.test(txt)) {
      max = Math.max(max, parseInt(txt, 10));
    }
  }
  return max;
}

function parseMovieList(root: HTMLElement): Movie[] {
  const movies: Movie[] = [];
  const seen = new Set<string>();
  const items = root.querySelectorAll(
    ".movie-item, .last-film-box li a.movie-item, .movie-carousel-top-item a, a.movie-item",
  );

  for (const item of items) {
    const parent = item.parentNode as HTMLElement | null;
    const link =
      item.tagName.toLowerCase() === "a"
        ? item
        : (item.querySelector("a") as HTMLElement | null);
    if (!link) continue;

    const href = link.getAttribute("href");
    if (!href) continue;
    const full = absolute(href)!;
    if (seen.has(full)) continue;

    const title = (link.getAttribute("title") || link.text || "").trim();
    const imgInLink = link.querySelector("img");
    const imgInParent = parent ? parent.querySelector("img") : null;
    const img = imgInLink || imgInParent;
    const thumb = absolute(
      img?.getAttribute("src") || img?.getAttribute("data-src"),
    );

    const ribbonViewedInLink = link.querySelector(".ribbon-viewed");
    const ribbonViewedInParent = parent?.querySelector(
      ".ribbon-viewed, .list-top-movie-item-view",
    );
    const view =
      ribbonViewedInLink?.text?.trim() ||
      ribbonViewedInParent?.text?.trim() ||
      null;

    const ribbon = link.querySelector(".ribbon-sub")?.text?.trim() || null;

    const codeMatch = title.match(/([A-Z]{2,6}[-_ ]?\d{2,5})/i);
    const code = codeMatch ? codeMatch[1].toUpperCase() : null;

    seen.add(full);
    movies.push({
      site: SITE_ID,
      title,
      url: full,
      thumbnail: thumb,
      view: view || null,
      ribbon,
      code,
    });
  }
  return movies;
}

async function crawlCategoryImpl(
  categoryUrl: string,
  page = 1,
  _filter?: string,
): Promise<CategoryPage> {
  const targetUrl = pageUrl(categoryUrl, page);
  const fullUrl = targetUrl.startsWith("http")
    ? targetUrl
    : `${BASE_URL}${targetUrl}`;
  const { data: html } = await client.get<string>(fullUrl);
  const root = parse(html);
  return {
    movies: parseMovieList(root),
    page,
    totalPages: detectTotalPages(root, page),
  };
}

async function searchMoviesImpl(
  keyword: string,
  page = 1,
): Promise<SearchPage> {
  const slug = encodeURIComponent(keyword.trim());
  const base = `${BASE_URL}/search/${slug}`;
  const url = page <= 1 ? `${base}/` : `${base}/page/${page}/`;
  const { data: html } = await client.get<string>(url);
  const root = parse(html);
  return {
    movies: parseMovieList(root),
    page,
    totalPages: detectTotalPages(root, page),
    keyword,
  };
}

async function crawlTagImpl(tagSlug: string, page = 1): Promise<TagPage> {
  let cleanSlug = tagSlug.trim();
  try {
    cleanSlug = decodeURIComponent(cleanSlug);
  } catch {
    // ignore
  }
  const slug = encodeURI(cleanSlug.replace(/\s+/g, "+"));
  const base = `${BASE_URL}/tag/${slug}`;
  const url = page <= 1 ? `${base}/` : `${base}/page/${page}/`;
  const { data: html } = await client.get<string>(url);
  const root = parse(html);
  const headerElem = root.querySelector("h2.header-list-index");
  const actorName = headerElem?.text?.trim() || cleanSlug.replace(/\+/g, " ");
  return {
    movies: parseMovieList(root),
    page,
    totalPages: detectTotalPages(root, page),
    tagSlug,
    actorName,
  };
}

// React Native base64 decoder safe fallback
function decodeBase64(b64: string): string {
  if (
    typeof globalThis !== "undefined" &&
    typeof (globalThis as any).atob === "function"
  ) {
    try {
      return (globalThis as any).atob(b64);
    } catch {
      // fallback
    }
  }

  // Pure JS atob implementation for React Native runtime
  const chars =
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=";
  let str = b64.replace(/=+$/, "");
  let output = "";

  if (str.length % 4 === 1) {
    throw new Error(
      "'atob' failed: The string to be decoded is not correctly encoded.",
    );
  }

  for (
    let bc = 0, bs = 0, buffer, idx = 0;
    (buffer = str.charAt(idx++));
    ~buffer && ((bs = bc % 4 ? bs * 64 + buffer : buffer), bc++ % 4)
      ? (output += String.fromCharCode(255 & (bs >> ((-2 * bc) & 6))))
      : 0
  ) {
    buffer = chars.indexOf(buffer);
  }

  return decodeURIComponent(escape(output));
}

function extractMasterFromHtml(html: string): string | null {
  const m1 = html.match(/file\s*:\s*window\.atob\(\s*["']([^"']+)["']\s*\)/);
  if (m1) {
    try {
      return decodeBase64(m1[1]);
    } catch (e) {
      console.warn("Failed to decode base64 master url:", e);
    }
  }

  const m2 = html.match(
    /(?:source|file)\s*:\s*["'](https?:\/\/[^"']+\.m3u8[^"']*)["']/i,
  );
  if (m2) {
    return m2[1];
  }

  return null;
}

async function parseMaster(masterUrl: string): Promise<Variant[]> {
  try {
    const { data: text } = await client.get<string>(masterUrl, {
      responseType: "text",
      transformResponse: [(d) => d],
    });

    if (!text || !text.includes("#EXT-X-STREAM-INF")) {
      const heightMatch = masterUrl.match(/-(\d{3,4})\.m3u8(?:\?|$)/);
      const height = heightMatch ? heightMatch[1] : null;
      const resolution = height ? `?x${height}` : "Auto";
      return [{ resolution, bandwidth: 0, url: masterUrl }];
    }

    const variants: Variant[] = [];
    const lines = text.split(/\r?\n/);
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      if (!line.startsWith("#EXT-X-STREAM-INF")) continue;
      const bw = line.match(/BANDWIDTH=(\d+)/);
      const res = line.match(/RESOLUTION=(\d+x\d+)/);
      for (let j = i + 1; j < lines.length; j++) {
        const next = lines[j].trim();
        if (next && !next.startsWith("#")) {
          const abs = new URL(next, masterUrl).toString();
          variants.push({
            resolution: res?.[1] ?? "Auto",
            bandwidth: bw ? parseInt(bw[1], 10) : 0,
            url: abs,
          });
          break;
        }
      }
    }
    return variants;
  } catch (err) {
    console.warn("Failed to parse master m3u8:", err);
    return [{ resolution: "Auto", bandwidth: 0, url: masterUrl }];
  }
}

function pickVariant(variants: Variant[], quality: string): Variant {
  if (!variants.length) {
    return { resolution: "Auto", bandwidth: 0, url: "" };
  }
  if (quality === "worst")
    return variants.reduce((a, b) => (b.bandwidth < a.bandwidth ? b : a));
  if (quality === "best")
    return variants.reduce((a, b) => (b.bandwidth > a.bandwidth ? b : a));
  return (
    variants.find((v) => v.resolution.endsWith(`x${quality}`)) ??
    variants.reduce((a, b) => (b.bandwidth > a.bandwidth ? b : a))
  );
}

async function getMovieDetailImpl(
  movieUrl: string,
  quality = "best",
): Promise<MovieDetail> {
  const fullMovieUrl = movieUrl.startsWith("http")
    ? movieUrl
    : `${BASE_URL}${movieUrl}`;
  const { data: html } = await client.get<string>(fullMovieUrl, {
    responseType: "text",
    transformResponse: [(d) => d],
  });
  const root = parse(html);

  const titleNode = root.querySelector("h1.header-title");
  const ogTitleNode = root.querySelector('meta[property="og:title"]');
  const title =
    titleNode?.text?.trim() ||
    ogTitleNode?.getAttribute("content")?.trim() ||
    "";

  const ogDescNode = root.querySelector('meta[property="og:description"]');
  const desc = ogDescNode?.getAttribute("content") || "";
  const codeMatch =
    desc.match(/\[([A-Z]+-\d+|[A-Z]+\d+)\]/) ||
    title.match(/([A-Z]{2,6}[-_ ]?\d{2,5})/i);
  const code = codeMatch ? codeMatch[1].toUpperCase() : null;

  const ogImageNode = root.querySelector('meta[property="og:image"]');
  const thumbnail = absolute(ogImageNode?.getAttribute("content"));

  const descNode = root.querySelector(
    "article#film-content-wrapper, .block-movie-content",
  );
  let fullDescription = desc;
  if (descNode) {
    // Clone by parsing the innerHTML of descNode
    const clone = parse(descNode.innerHTML);
    const unwanted = clone.querySelectorAll(
      'img, script, style, .ads, [class*="ads"], .category, .blog_tag',
    );
    for (const el of unwanted) {
      el.remove();
    }
    fullDescription = clone.text.replace(/\s+/g, " ").trim() || desc;
  }

  const categories: { name: string; url: string | null }[] = [];
  const catNodes = root.querySelectorAll(".category a");
  for (const el of catNodes) {
    const name = el.text.trim();
    if (name) categories.push({ name, url: absolute(el.getAttribute("href")) });
  }

  const tags: { name: string; url: string | null }[] = [];
  const tagNodes = root.querySelectorAll(
    ".blog_tag .tag-link, .tags a, .blog_tag a",
  );
  for (const el of tagNodes) {
    const name = el.text.trim().replace(/^#/, "");
    if (name) tags.push({ name, url: absolute(el.getAttribute("href")) });
  }

  const videoElement = root.querySelector("#video");
  const movieId = videoElement?.getAttribute("data-id") || null;

  const master = extractMasterFromHtml(html);
  let video: VideoLinks;
  if (!master) {
    video = { master: null, playlist: null, variants: [] };
  } else {
    const variants = await parseMaster(master);
    if (!variants.length) {
      video = { master, playlist: master, variants: [] };
    } else {
      video = {
        master,
        playlist: pickVariant(variants, quality).url,
        variants,
      };
    }
  }

  const related = parseMovieList(root);

  return {
    url: fullMovieUrl,
    site: SITE_ID,
    title,
    code,
    shortDescription: desc ? desc.slice(0, 500) : null,
    thumbnail,
    fullDescription,
    categories,
    tags,
    views: null,
    movieId,
    video,
    related,
  };
}

async function getRandomMoviesImpl(): Promise<Movie[]> {
  try {
    const { data } = await client.post<{ movies: string; total: number }>(
      "/rand",
      new URLSearchParams(),
      {
        headers: {
          "X-Requested-With": "XMLHttpRequest",
          "Content-Type": "application/x-www-form-urlencoded",
        },
      },
    );

    if (!data?.movies) return [];
    const root = parse(data.movies);
    return parseMovieList(root);
  } catch (e) {
    console.warn("Failed to fetch random movies:", e);
    return [];
  }
}

function parseTrendingTags(root: HTMLElement): TrendingTag[] {
  // JavHDz renders tags in .right-box-tag or .tag-box containers (e.g. "Từ khóa nổi bật", "Top tìm kiếm")
  const boxes = root.querySelectorAll(
    "div.right-box-tag, div.tag-box, div.box-tags",
  );
  const linkElements =
    boxes.length > 0
      ? boxes.flatMap((b) => b.querySelectorAll("a.tag-link, a"))
      : root.querySelectorAll(".right-box-tag a, .tag-box a, a.tag-link");

  const seen = new Set<string>();
  const tags: TrendingTag[] = [];

  for (const el of linkElements) {
    const rawName = (el.text || el.getAttribute("title") || "").trim();
    if (!rawName || rawName.length < 2) continue;

    const href = el.getAttribute("href") || "";
    let slug = rawName.replace(/\s+/g, "+");
    const match = href.match(/\/tag\/([^/]+)/);
    if (match) {
      try {
        slug = decodeURIComponent(match[1]);
      } catch {
        slug = match[1];
      }
    }

    const key = rawName.toLowerCase();
    if (!seen.has(key)) {
      seen.add(key);
      tags.push({
        name: rawName,
        slug,
        url: href ? absolute(href) || undefined : undefined,
      });
    }
  }

  return tags;
}

let cachedTrendingTags: { tags: TrendingTag[]; timestamp: number } | null =
  null;

async function getTrendingTagsImpl(
  forceRefresh = false,
): Promise<TrendingTag[]> {
  // If memory cache is valid and not forced, return it immediately
  if (
    !forceRefresh &&
    cachedTrendingTags &&
    Date.now() - cachedTrendingTags.timestamp < 10 * 60 * 1000 &&
    cachedTrendingTags.tags.length > 0
  ) {
    return cachedTrendingTags.tags;
  }

  // 1. Fetch live from internet home page
  try {
    const { data: html } = await client.get<string>("/");
    const root = parse(html);
    const tags = parseTrendingTags(root);
    if (tags.length > 0) {
      cachedTrendingTags = { tags, timestamp: Date.now() };
      StorageService.saveTrendingTags(tags).catch((e) =>
        console.warn("Failed to persist trending tags to storage:", e),
      );
      return tags;
    }
  } catch (err) {
    console.warn("Failed to fetch trending tags from home page:", err);
  }

  // 2. Fetch live from internet video page fallback
  try {
    const { data: html } = await client.get<string>("/video/");
    const root = parse(html);
    const tags = parseTrendingTags(root);
    if (tags.length > 0) {
      cachedTrendingTags = { tags, timestamp: Date.now() };
      StorageService.saveTrendingTags(tags).catch((e) =>
        console.warn("Failed to persist trending tags to storage:", e),
      );
      return tags;
    }
  } catch (err) {
    console.warn("Failed to fetch trending tags from /video/:", err);
  }

  // 3. Fallback to memory cache if available
  if (cachedTrendingTags && cachedTrendingTags.tags.length > 0) {
    return cachedTrendingTags.tags;
  }

  // 4. Fallback to offline stored tags previously fetched from internet
  try {
    const saved = await StorageService.getSavedTrendingTags();
    if (saved && saved.length > 0) {
      cachedTrendingTags = { tags: saved, timestamp: Date.now() };
      return saved;
    }
  } catch (err) {
    console.warn("Failed to read saved trending tags from storage:", err);
  }

  // 5. Completely empty if offline and never loaded from internet before
  return [];
}

export const javhdz: SiteAdapter = {
  id: SITE_ID,
  name: "JavHDz",
  get baseUrl() {
    return BASE_URL;
  },
  categories: CATEGORIES,
  setBaseUrl: setBase,
  getBaseUrl: () => BASE_URL,
  categoryUrl(slug: string) {
    const c = CATEGORIES.find((item) => item.slug === slug);
    return c ? `${BASE_URL}${c.path}` : null;
  },
  crawlCategory: crawlCategoryImpl,
  getMovieDetail: getMovieDetailImpl,
  searchMovies: searchMoviesImpl,
  crawlTag: crawlTagImpl,
  getRandomMovies: getRandomMoviesImpl,
  getTrendingTags: getTrendingTagsImpl,
};
