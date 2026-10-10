export interface SiteCategory {
  slug: string;
  label: string;
  path: string;
}

export interface Movie {
  site: string;
  title: string;
  url: string;
  thumbnail: string | null;
  view?: string | null;
  ribbon?: string | null;
  code?: string | null;
}

export interface WatchProgress {
  movie: Movie;
  currentTime: number;
  duration: number;
  progress: number;
  updatedAt: number;
}

export interface CategoryPage {
  movies: Movie[];
  page: number;
  totalPages: number;
}

export interface SearchPage {
  movies: Movie[];
  page: number;
  totalPages: number;
  keyword: string;
}

export interface TagPage {
  movies: Movie[];
  page: number;
  totalPages: number;
  tagSlug: string;
  actorName?: string;
}

export interface Variant {
  resolution: string;
  bandwidth: number;
  url: string;
}

export interface VideoLinks {
  master: string | null;
  playlist: string | null;
  variants: Variant[];
}

export interface MovieDetail {
  url: string;
  site: string;
  title: string;
  code: string | null;
  shortDescription: string | null;
  thumbnail: string | null;
  fullDescription: string;
  categories: { name: string; url: string | null }[];
  tags: { name: string; url: string | null }[];
  views: string | null;
  movieId: string | null;
  video: VideoLinks;
  related: Movie[];
}

export interface TrendingTag {
  name: string;
  slug: string;
  url?: string;
}

export interface SiteAdapter {
  id: string;
  name: string;
  baseUrl: string;
  categories: SiteCategory[];
  setBaseUrl: (url: string) => void;
  getBaseUrl: () => string;
  categoryUrl: (slug: string) => string | null;
  crawlCategory: (categoryUrl: string, page?: number, filter?: string) => Promise<CategoryPage>;
  getMovieDetail: (movieUrl: string, quality?: string) => Promise<MovieDetail>;
  searchMovies: (keyword: string, page?: number) => Promise<SearchPage>;
  crawlTag: (tagSlug: string, page?: number) => Promise<TagPage>;
  getRandomMovies: () => Promise<Movie[]>;
  getTrendingTags: (forceRefresh?: boolean) => Promise<TrendingTag[]>;
}

