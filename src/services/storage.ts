import AsyncStorage from '@react-native-async-storage/async-storage';
import { Movie, TrendingTag, WatchProgress } from '@/services/types';

const FAVORITES_KEY = '@hztube_favorites';
const HISTORY_KEY = '@hztube_history';
const CUSTOM_DOMAIN_KEY = '@hztube_custom_domain';
const THEME_MODE_KEY = '@hztube_theme_mode';
const ACCENT_COLOR_KEY = '@hztube_accent_color';
const RECENT_SEARCHES_KEY = '@hztube_recent_searches';
const CONTINUE_WATCHING_KEY = '@hztube_continue_watching';
const PRIVACY_PROTECTION_KEY = '@hztube_privacy_protection';
const INCOGNITO_MODE_KEY = '@hztube_incognito_mode';
const TRENDING_TAGS_KEY = '@hztube_trending_tags';

let isIncognitoMemory = false;

function normalizeMovieUrl(url: string): string {
  if (!url) return '';
  return url.trim().replace(/\/+$/, '').toLowerCase();
}

export const StorageService = {
  async getThemeMode(): Promise<'dark' | 'light' | 'system' | null> {
    try {
      const mode = await AsyncStorage.getItem(THEME_MODE_KEY);
      if (mode === 'dark' || mode === 'light' || mode === 'system') return mode;
      return null;
    } catch {
      return null;
    }
  },

  async setThemeMode(mode: 'dark' | 'light' | 'system'): Promise<void> {
    try {
      await AsyncStorage.setItem(THEME_MODE_KEY, mode);
    } catch {
      // ignore
    }
  },

  async getAccentColor(): Promise<string | null> {
    try {
      return await AsyncStorage.getItem(ACCENT_COLOR_KEY);
    } catch {
      return null;
    }
  },

  async setAccentColor(color: string): Promise<void> {
    try {
      await AsyncStorage.setItem(ACCENT_COLOR_KEY, color);
    } catch {
      // ignore
    }
  },

  async getCustomDomain(): Promise<string | null> {
    try {
      return await AsyncStorage.getItem(CUSTOM_DOMAIN_KEY);
    } catch {
      return null;
    }
  },

  async setCustomDomain(domain: string): Promise<void> {
    try {
      const clean = domain.trim().replace(/\/+$/, '');
      await AsyncStorage.setItem(CUSTOM_DOMAIN_KEY, clean);
    } catch {
      // ignore
    }
  },

  async resetCustomDomain(): Promise<void> {
    try {
      await AsyncStorage.removeItem(CUSTOM_DOMAIN_KEY);
    } catch {
      // ignore
    }
  },

  async getFavorites(): Promise<Movie[]> {
    try {
      const data = await AsyncStorage.getItem(FAVORITES_KEY);
      return data ? JSON.parse(data) : [];
    } catch {
      return [];
    }
  },

  async isFavorite(movieUrl: string): Promise<boolean> {
    const list = await this.getFavorites();
    return list.some((item) => item.url === movieUrl);
  },

  async toggleFavorite(movie: Movie): Promise<boolean> {
    try {
      const list = await this.getFavorites();
      const exists = list.some((item) => item.url === movie.url);
      let updated: Movie[];
      if (exists) {
        updated = list.filter((item) => item.url !== movie.url);
      } else {
        updated = [movie, ...list];
      }
      await AsyncStorage.setItem(FAVORITES_KEY, JSON.stringify(updated));
      return !exists;
    } catch {
      return false;
    }
  },

  async getHistory(): Promise<Movie[]> {
    try {
      const data = await AsyncStorage.getItem(HISTORY_KEY);
      return data ? JSON.parse(data) : [];
    } catch {
      return [];
    }
  },

  async addToHistory(movie: Movie): Promise<void> {
    if (isIncognitoMemory) return; // Chế độ ẩn danh: không ghi nhận lịch sử xem
    try {
      const list = await this.getHistory();
      const filtered = list.filter((item) => item.url !== movie.url);
      const updated = [movie, ...filtered].slice(0, 50); // keep last 50
      await AsyncStorage.setItem(HISTORY_KEY, JSON.stringify(updated));
    } catch {
      // ignore
    }
  },

  async clearHistory(): Promise<void> {
    try {
      await AsyncStorage.removeItem(HISTORY_KEY);
    } catch {
      // ignore
    }
  },

  async clearFavorites(): Promise<void> {
    try {
      await AsyncStorage.removeItem(FAVORITES_KEY);
    } catch {
      // ignore
    }
  },

  async getRecentSearches(): Promise<string[]> {
    try {
      const data = await AsyncStorage.getItem(RECENT_SEARCHES_KEY);
      return data ? JSON.parse(data) : [];
    } catch {
      return [];
    }
  },

  async addRecentSearch(query: string): Promise<void> {
    if (isIncognitoMemory) return; // Chế độ ẩn danh: không lưu tìm kiếm
    try {
      const clean = query.trim();
      if (!clean) return;
      const list = await this.getRecentSearches();
      const filtered = list.filter((item) => item.toLowerCase() !== clean.toLowerCase());
      const updated = [clean, ...filtered].slice(0, 10);
      await AsyncStorage.setItem(RECENT_SEARCHES_KEY, JSON.stringify(updated));
    } catch {
      // ignore
    }
  },

  async clearRecentSearches(): Promise<void> {
    try {
      await AsyncStorage.removeItem(RECENT_SEARCHES_KEY);
    } catch {
      // ignore
    }
  },

  async getContinueWatching(): Promise<WatchProgress[]> {
    try {
      const data = await AsyncStorage.getItem(CONTINUE_WATCHING_KEY);
      return data ? JSON.parse(data) : [];
    } catch {
      return [];
    }
  },

  async getWatchProgress(movieUrl: string): Promise<WatchProgress | null> {
    try {
      const norm = normalizeMovieUrl(movieUrl);
      const list = await this.getContinueWatching();
      return (
        list.find((item) => normalizeMovieUrl(item.movie.url) === norm) || null
      );
    } catch {
      return null;
    }
  },

  async saveWatchProgress(progress: {
    movie: Movie;
    currentTime: number;
    duration: number;
  }): Promise<void> {
    if (isIncognitoMemory) return; // Chế độ ẩn danh: không lưu tiến độ xem
    try {
      const { movie, currentTime, duration } = progress;
      if (currentTime < 2) return; // Don't track if watched less than 2s

      const norm = normalizeMovieUrl(movie.url);
      const list = await this.getContinueWatching();
      const filtered = list.filter(
        (item) => normalizeMovieUrl(item.movie.url) !== norm
      );

      // If finished (>95%), remove from continue watching list
      if (duration > 0 && currentTime / duration >= 0.95) {
        await AsyncStorage.setItem(CONTINUE_WATCHING_KEY, JSON.stringify(filtered));
        return;
      }

      const calculatedProgress =
        duration > 0
          ? Math.min(1, Math.max(0.04, currentTime / duration))
          : 0.05;

      const item: WatchProgress = {
        movie,
        currentTime: Math.floor(currentTime),
        duration: Math.max(0, Math.floor(duration)),
        progress: calculatedProgress,
        updatedAt: Date.now(),
      };

      const updated = [item, ...filtered].slice(0, 50);
      await AsyncStorage.setItem(CONTINUE_WATCHING_KEY, JSON.stringify(updated));
    } catch {
      // ignore
    }
  },

  async removeContinueWatching(movieUrl: string): Promise<void> {
    try {
      const norm = normalizeMovieUrl(movieUrl);
      const list = await this.getContinueWatching();
      const filtered = list.filter(
        (item) => normalizeMovieUrl(item.movie.url) !== norm
      );
      await AsyncStorage.setItem(CONTINUE_WATCHING_KEY, JSON.stringify(filtered));
    } catch {
      // ignore
    }
  },

  async clearContinueWatching(): Promise<void> {
    try {
      await AsyncStorage.removeItem(CONTINUE_WATCHING_KEY);
    } catch {
      // ignore
    }
  },

  async getPrivacyProtection(): Promise<boolean> {
    try {
      const val = await AsyncStorage.getItem(PRIVACY_PROTECTION_KEY);
      if (val === null) return true; // Bật mặc định để bảo vệ quyền riêng tư
      return val === 'true';
    } catch {
      return true;
    }
  },

  async setPrivacyProtection(enabled: boolean): Promise<void> {
    try {
      await AsyncStorage.setItem(PRIVACY_PROTECTION_KEY, enabled ? 'true' : 'false');
    } catch {
      // ignore
    }
  },

  isIncognito(): boolean {
    return isIncognitoMemory;
  },

  async getIncognito(): Promise<boolean> {
    try {
      const val = await AsyncStorage.getItem(INCOGNITO_MODE_KEY);
      isIncognitoMemory = val === 'true';
      return isIncognitoMemory;
    } catch {
      return false;
    }
  },

  async setIncognito(enabled: boolean): Promise<void> {
    isIncognitoMemory = enabled;
    try {
      await AsyncStorage.setItem(INCOGNITO_MODE_KEY, enabled ? 'true' : 'false');
    } catch {
      // ignore
    }
  },

  async getSavedTrendingTags(): Promise<TrendingTag[]> {
    try {
      const data = await AsyncStorage.getItem(TRENDING_TAGS_KEY);
      if (data) {
        const parsed = JSON.parse(data);
        if (Array.isArray(parsed) && parsed.length > 0) return parsed;
      }
      return [];
    } catch {
      return [];
    }
  },

  async saveTrendingTags(tags: TrendingTag[]): Promise<void> {
    try {
      if (Array.isArray(tags) && tags.length > 0) {
        await AsyncStorage.setItem(TRENDING_TAGS_KEY, JSON.stringify(tags));
      }
    } catch {
      // ignore
    }
  },
};

