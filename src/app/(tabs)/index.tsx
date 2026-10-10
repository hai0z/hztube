/* eslint-disable react-hooks/set-state-in-effect */
import { MovieCard } from "@/components/movie-card";
import { IncognitoButton } from "@/components/incognito-button";
import { useAppTheme } from "@/context/theme-context";
import { javhdz } from "@/services/javhdz";
import { StorageService } from "@/services/storage";
import { Movie, SiteCategory, WatchProgress } from "@/services/types";
import { Ionicons } from "@expo/vector-icons";
import * as Haptics from "expo-haptics";
import { Image } from "expo-image";
import { LinearGradient } from "expo-linear-gradient";
import { Link, useFocusEffect, useRouter } from "expo-router";
import React, {
  useCallback,
  useEffect,
  useMemo,
  useRef,
  useState,
} from "react";
import {
  ActivityIndicator,
  Alert,
  Dimensions,
  FlatList,
  NativeScrollEvent,
  NativeSyntheticEvent,
  Platform,
  Pressable,
  RefreshControl,
  ScrollView,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from "react-native";
import { SafeAreaView } from "react-native-safe-area-context";

const { width: SCREEN_WIDTH } = Dimensions.get("window");
const BILLBOARD_WIDTH = SCREEN_WIDTH - 32;
const BILLBOARD_HEIGHT = 285;
const SHELF_CARD_WIDTH = 220;

// Isolated, memoized BillboardSlideItem so each slide can manage its favorite state & badges independently
const BillboardSlideItem = React.memo<{
  movie: Movie;
  tagLabel: string;
  tagIcon: keyof typeof Ionicons.glyphMap;
  onSelectMovie: (movie: Movie) => void;
}>(function BillboardSlideItem({ movie, tagLabel, tagIcon, onSelectMovie }) {
  const { colors, isDark } = useAppTheme();
  const [isFav, setIsFav] = useState<boolean>(false);

  useEffect(() => {
    let isMounted = true;
    StorageService.isFavorite(movie.url).then((fav) => {
      if (isMounted) setIsFav(fav);
    });
    return () => {
      isMounted = false;
    };
  }, [movie.url]);

  const handleToggleFav = async () => {
    if (Platform.OS !== "web") {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    }
    const nextState = await StorageService.toggleFavorite(movie);
    setIsFav(nextState);
  };

  const isVietsub =
    movie.title?.toLowerCase().includes("vietsub") ||
    movie.ribbon?.toLowerCase().includes("sub") ||
    movie.ribbon?.toLowerCase().includes("thuyết minh");

  const resolutionTag = useMemo(() => {
    const titleUpper = (movie.title || "").toUpperCase();
    if (titleUpper.includes("4K")) return "4K HDR";
    if (titleUpper.includes("FHD") || titleUpper.includes("1080P"))
      return "FHD";
    if (movie.ribbon && !isVietsub) return movie.ribbon.toUpperCase();
    return "HD";
  }, [movie.title, movie.ribbon, isVietsub]);

  const billboardCardStyle = StyleSheet.flatten([
    styles.billboardCard,
    {
      backgroundColor: isDark ? "#12141C" : colors.card,
      borderColor: isDark
        ? "rgba(255, 255, 255, 0.12)"
        : colors.cardBorder,
    },
  ]);

  return (
    <View style={styles.billboardSlideWrapper}>
      <Link
        href={{
          pathname: "/detail",
          params: {
            url: movie.url,
            title: movie.title,
            thumbnail: movie.thumbnail || "",
          },
        }}
        asChild
      >
        <Pressable
          style={billboardCardStyle}
          onPress={() => onSelectMovie(movie)}
        >
          <Link.AppleZoom>
            <Image
              source={
                movie.thumbnail
                  ? { uri: movie.thumbnail }
                  : require("@/assets/images/icon.png")
              }
              style={styles.billboardImage}
              contentFit="cover"
              transition={300}
            />
          </Link.AppleZoom>

        {/* Top subtle vignette */}
        <LinearGradient
          colors={["rgba(0, 0, 0, 0.5)", "transparent"]}
          style={styles.billboardTopVignette}
        />

        {/* Cinematic multi-stop bottom gradient */}
        <LinearGradient
          colors={[
            "transparent",
            "rgba(8, 9, 12, 0.25)",
            "rgba(8, 9, 12, 0.72)",
            "rgba(8, 9, 12, 0.96)",
          ]}
          locations={[0, 0.35, 0.65, 1]}
          style={styles.billboardOverlay}
        />

        {/* Top Accessory Bar: Badges + Quick Favorite */}
        <View style={styles.billboardTopBar}>
          <View style={styles.topBadgeRow}>
            <View
              style={[
                styles.featuredBadge,
                {
                  backgroundColor: colors.primaryAlpha,
                  borderColor: colors.primary,
                },
              ]}
            >
              <Ionicons name={tagIcon} size={11} color={colors.primary} />
              <Text
                style={[styles.featuredBadgeText, { color: colors.primary }]}
              >
                {tagLabel}
              </Text>
            </View>

            {movie.code ? (
              <View style={styles.codeBadge}>
                <Text style={styles.codeText}>{movie.code}</Text>
              </View>
            ) : null}
          </View>

          <TouchableOpacity
            activeOpacity={0.75}
            style={[styles.favButton, isFav && styles.favButtonActive]}
            onPress={(e) => {
              e.stopPropagation?.();
              handleToggleFav();
            }}
            hitSlop={{ top: 8, bottom: 8, left: 8, right: 8 }}
          >
            <Ionicons
              name={isFav ? "heart" : "heart-outline"}
              size={17}
              color={isFav ? "#FF2E74" : "#FFFFFF"}
            />
          </TouchableOpacity>
        </View>

        {/* Bottom billboard content */}
        <View style={styles.billboardContent}>
          {/* Dynamic Badges */}
          <View style={styles.billboardMetaRow}>
            {isVietsub && (
              <View style={styles.vietsubBadge}>
                <Ionicons
                  name="chatbubble-ellipses"
                  size={10}
                  color="#FFB800"
                />
                <Text style={styles.vietsubText}>VIETSUB</Text>
              </View>
            )}
            <View style={styles.hdBadge}>
              <Text style={styles.hdText}>{resolutionTag}</Text>
            </View>
            {movie.view ? (
              <View style={styles.durationBadge}>
                <Ionicons name="eye-outline" size={10} color="#CBD5E1" />
                <Text style={styles.durationText}>{movie.view}</Text>
              </View>
            ) : null}
          </View>

          {/* Title */}
          <Text style={styles.billboardTitle} numberOfLines={2}>
            {movie.title}
          </Text>

          {/* Apple TV Action Buttons */}
          <View style={styles.billboardBtnRow}>
            <TouchableOpacity
              activeOpacity={0.85}
              style={[
                styles.playButton,
                {
                  backgroundColor: colors.primary,
                  shadowColor: colors.primary,
                },
              ]}
              onPress={() => onSelectMovie(movie)}
            >
              <Ionicons name="play" size={15} color="#FFFFFF" />
              <Text style={styles.playButtonText}>Xem ngay</Text>
            </TouchableOpacity>

            <TouchableOpacity
              activeOpacity={0.8}
              style={styles.infoButton}
              onPress={() => onSelectMovie(movie)}
            >
              <Ionicons
                name="information-circle-outline"
                size={17}
                color="#FFFFFF"
              />
              <Text style={styles.infoButtonText}>Chi tiết</Text>
            </TouchableOpacity>
          </View>
        </View>
      </Pressable>
    </Link>
  </View>
);
});

// Isolated, memoized BillboardCarousel so hero state updates don't re-render parent or siblings
const BillboardCarousel = React.memo<{
  movies: Movie[];
  onSelectMovie: (movie: Movie) => void;
}>(function BillboardCarousel({ movies, onSelectMovie }) {
  const { colors, isDark } = useAppTheme();
  const [activeIndex, setActiveIndex] = useState<number>(0);
  const scrollRef = useRef<ScrollView>(null);
  const isInteracting = useRef<boolean>(false);

  // Auto-play timer
  useEffect(() => {
    if (movies.length <= 1) return;

    const timer = setInterval(() => {
      if (isInteracting.current) return;
      setActiveIndex((prev) => {
        const next = (prev + 1) % movies.length;
        scrollRef.current?.scrollTo({
          x: next * SCREEN_WIDTH,
          animated: true,
        });
        return next;
      });
    }, 4500);

    return () => clearInterval(timer);
  }, [movies.length]);

  const handleMomentumScrollEnd = (
    e: NativeSyntheticEvent<NativeScrollEvent>,
  ) => {
    isInteracting.current = false;
    const index = Math.round(e.nativeEvent.contentOffset.x / SCREEN_WIDTH);
    if (index >= 0 && index < movies.length) {
      setActiveIndex(index);
    }
  };

  const handleScrollBeginDrag = () => {
    isInteracting.current = true;
  };

  const handleScrollEndDrag = () => {
    setTimeout(() => {
      isInteracting.current = false;
    }, 300);
  };

  const handleDotPress = (index: number) => {
    if (Platform.OS !== "web") Haptics.selectionAsync();
    setActiveIndex(index);
    scrollRef.current?.scrollTo({
      x: index * SCREEN_WIDTH,
      animated: true,
    });
  };

  if (movies.length === 0) return null;

  return (
    <View style={styles.billboardSection}>
      <ScrollView
        ref={scrollRef}
        horizontal
        pagingEnabled
        showsHorizontalScrollIndicator={false}
        nestedScrollEnabled={true}
        onScrollBeginDrag={handleScrollBeginDrag}
        onScrollEndDrag={handleScrollEndDrag}
        onMomentumScrollEnd={handleMomentumScrollEnd}
        decelerationRate="fast"
      >
        {movies.map((movie, idx) => (
          <BillboardSlideItem
            key={`${movie.url}-${idx}`}
            movie={movie}
            tagLabel="CHỌN LỌC"
            tagIcon="sparkles"
            onSelectMovie={onSelectMovie}
          />
        ))}
      </ScrollView>

      {/* Apple TV Dot Indicators */}
      <View style={styles.paginationRow}>
        {movies.map((_, idx) => (
          <TouchableOpacity
            key={idx}
            activeOpacity={0.7}
            onPress={() => handleDotPress(idx)}
            hitSlop={{ top: 12, bottom: 12, left: 8, right: 8 }}
          >
            <View
              style={[
                styles.dot,
                idx === activeIndex
                  ? [styles.activeDot, { backgroundColor: colors.primary }]
                  : [
                      styles.inactiveDot,
                      {
                        backgroundColor: isDark
                          ? "rgba(255, 255, 255, 0.25)"
                          : "rgba(0, 0, 0, 0.16)",
                      },
                    ],
              ]}
            />
          </TouchableOpacity>
        ))}
      </View>
    </View>
  );
});

const CONTINUE_CARD_WIDTH = 230;
const CONTINUE_CARD_HEIGHT = 130;

const formatRemainingTime = (currentTime: number, duration: number): string => {
  if (duration <= 0) {
    const mins = Math.floor(currentTime / 60);
    const secs = Math.floor(currentTime % 60);
    if (mins < 1) return `Đã xem ${secs}s`;
    return `Đã xem ${mins} phút`;
  }
  const remaining = Math.max(0, duration - currentTime);
  const remMinutes = Math.round(remaining / 60);
  if (remMinutes < 1) return "Còn dưới 1 phút";
  if (remMinutes >= 60) {
    const h = Math.floor(remMinutes / 60);
    const m = remMinutes % 60;
    return `Còn ${h}h ${m}p`;
  }
  return `Còn ${remMinutes} phút`;
};

// Isolated, memoized ContinueWatchingShelf component
const ContinueWatchingShelf = React.memo<{
  items: WatchProgress[];
  onSelectMovie: (movie: Movie) => void;
  onRemoveItem: (movieUrl: string) => void;
  onClearAll: () => void;
}>(function ContinueWatchingShelf({
  items,
  onSelectMovie,
  onRemoveItem,
  onClearAll,
}) {
  const { colors } = useAppTheme();
  if (items.length === 0) return null;

  return (
    <View style={styles.shelfContainer}>
      <View style={styles.shelfHeader}>
        <View>
          <View style={styles.continueTitleRow}>
            <Ionicons name="play-circle" size={17} color={colors.primary} />
            <Text style={[styles.shelfTitle, { color: colors.text }]}>
              Tiếp tục xem
            </Text>
          </View>
          <Text style={[styles.shelfSubtitle, { color: colors.textSecondary }]}>
            Tiếp tục thưởng thức các tập phim đang xem dở
          </Text>
        </View>
        {items.length > 1 ? (
          <TouchableOpacity style={styles.seeAllBtn} onPress={onClearAll}>
            <Text style={[styles.clearAllLinkText, { color: colors.textMuted }]}>
              Xóa tất cả
            </Text>
          </TouchableOpacity>
        ) : null}
      </View>

      <ScrollView
        horizontal
        showsHorizontalScrollIndicator={false}
        nestedScrollEnabled={true}
        contentContainerStyle={styles.shelfScroll}
      >
        {items.map((item, idx) => {
          const progressPercent = Math.min(
            100,
            Math.max(4, Math.round(item.progress * 100)),
          );
          return (
            <View
              key={`continue-${item.movie.url}-${idx}`}
              style={styles.continueCardContainer}
            >
              <TouchableOpacity
                activeOpacity={0.88}
                style={[
                  styles.continueThumbCard,
                  {
                    backgroundColor: colors.card,
                    borderColor: colors.cardBorder,
                  },
                ]}
                onPress={() => onSelectMovie(item.movie)}
              >
                <Image
                  source={
                    item.movie.thumbnail
                      ? { uri: item.movie.thumbnail }
                      : require("@/assets/images/icon.png")
                  }
                  style={styles.continueThumbImage}
                  contentFit="cover"
                  transition={200}
                />
                <LinearGradient
                  colors={["transparent", "rgba(0, 0, 0, 0.65)"]}
                  style={styles.continueThumbOverlay}
                />

                {/* Center Glass Play Button */}
                <View style={styles.continuePlayCircle}>
                  <Ionicons name="play" size={16} color="#FFFFFF" />
                </View>

                {/* Top Right Quick Dismiss Button */}
                <TouchableOpacity
                  style={styles.continueCloseBtn}
                  onPress={() => onRemoveItem(item.movie.url)}
                  hitSlop={{ top: 8, bottom: 8, left: 8, right: 8 }}
                >
                  <Ionicons name="close" size={12} color="#FFFFFF" />
                </TouchableOpacity>

                {/* Bottom Progress Bar */}
                <View style={styles.continueProgressTrack}>
                  <View
                    style={[
                      styles.continueProgressFill,
                      {
                        width: `${progressPercent}%`,
                        backgroundColor: colors.primary,
                      },
                    ]}
                  />
                </View>
              </TouchableOpacity>

              {/* Title & Remaining Time */}
              <TouchableOpacity
                activeOpacity={0.8}
                onPress={() => onSelectMovie(item.movie)}
                style={styles.continueMetaInfo}
              >
                <View style={styles.continueTimeRow}>
                  <Text
                    style={[
                      styles.continueRemainingText,
                      { color: colors.primary },
                    ]}
                  >
                    {formatRemainingTime(item.currentTime, item.duration)}
                  </Text>
                  {item.movie.code ? (
                    <Text
                      style={[
                        styles.continueCodeText,
                        { color: colors.textMuted },
                      ]}
                    >
                      {item.movie.code}
                    </Text>
                  ) : null}
                </View>
                <Text
                  style={[styles.continueMovieTitle, { color: colors.text }]}
                  numberOfLines={1}
                >
                  {item.movie.title}
                </Text>
              </TouchableOpacity>
            </View>
          );
        })}
      </ScrollView>
    </View>
  );
});

// Isolated, memoized TrendingShelf component
const TrendingShelf = React.memo<{
  movies: Movie[];
  onSeeAll: () => void;
}>(function TrendingShelf({ movies, onSeeAll }) {
  const { colors } = useAppTheme();
  if (movies.length === 0) return null;

  return (
    <View style={styles.shelfContainer}>
      <View style={styles.shelfHeader}>
        <View>
          <Text style={[styles.shelfTitle, { color: colors.text }]}>
            Top Thịnh Hành
          </Text>
          <Text style={[styles.shelfSubtitle, { color: colors.textSecondary }]}>
            Được xem nhiều nhất hôm nay
          </Text>
        </View>
        <TouchableOpacity style={styles.seeAllBtn} onPress={onSeeAll}>
          <Text style={[styles.seeAllText, { color: colors.primary }]}>
            Xem tất cả
          </Text>
          <Ionicons name="chevron-forward" size={14} color={colors.primary} />
        </TouchableOpacity>
      </View>

      <ScrollView
        horizontal
        showsHorizontalScrollIndicator={false}
        nestedScrollEnabled={true}
        contentContainerStyle={styles.shelfScroll}
      >
        {movies.map((movie, idx) => (
          <MovieCard
            key={`trending-${movie.url}-${idx}`}
            movie={movie}
            width={SHELF_CARD_WIDTH}
            rank={idx + 1}
            style={styles.shelfCard}
          />
        ))}
      </ScrollView>
    </View>
  );
});

export default function HomeScreen() {
  const router = useRouter();
  const { colors } = useAppTheme();
  const categories = javhdz.categories;
  const [selectedCategory, setSelectedCategory] = useState<SiteCategory>(
    categories[0],
  );
  const [movies, setMovies] = useState<Movie[]>([]);
  const [trendingMovies, setTrendingMovies] = useState<Movie[]>([]);
  const [continueWatching, setContinueWatching] = useState<WatchProgress[]>([]);
  const [page, setPage] = useState<number>(1);
  const [totalPages, setTotalPages] = useState<number>(1);
  const [loading, setLoading] = useState<boolean>(true);
  const [loadingMore, setLoadingMore] = useState<boolean>(false);
  const [refreshing, setRefreshing] = useState<boolean>(false);

  // Reload Continue Watching list whenever screen is focused
  useFocusEffect(
    useCallback(() => {
      StorageService.getContinueWatching().then(setContinueWatching);
    }, []),
  );

  const handleRemoveContinueWatching = useCallback(async (movieUrl: string) => {
    if (Platform.OS !== "web") Haptics.selectionAsync();
    await StorageService.removeContinueWatching(movieUrl);
    setContinueWatching((prev) =>
      prev.filter((item) => item.movie.url !== movieUrl),
    );
  }, []);

  const handleClearAllContinueWatching = useCallback(() => {
    Alert.alert(
      "Xóa tiếp tục xem",
      "Bạn có chắc muốn xóa tất cả phim trong danh sách Tiếp tục xem không?",
      [
        { text: "Hủy", style: "cancel" },
        {
          text: "Xóa tất cả",
          style: "destructive",
          onPress: async () => {
            if (Platform.OS !== "web") {
              Haptics.notificationAsync(
                Haptics.NotificationFeedbackType.Success,
              );
            }
            await StorageService.clearContinueWatching();
            setContinueWatching([]);
          },
        },
      ],
    );
  }, []);

  const fetchMovies = useCallback(
    async (cat: SiteCategory, pageNum: number, isRefresh = false) => {
      try {
        if (pageNum === 1 && !isRefresh) {
          setLoading(true);
        }
        const [catResult, trendingResult] = await Promise.all([
          javhdz.crawlCategory(cat.path, pageNum),
          pageNum === 1
            ? javhdz
                .crawlCategory("/trending/", 1)
                .catch(() => ({ movies: [] }))
            : Promise.resolve(null),
        ]);

        if (pageNum === 1) {
          setMovies(catResult.movies);
          if (trendingResult && trendingResult.movies.length > 0) {
            setTrendingMovies(trendingResult.movies);
          }
        } else {
          setMovies((prev) => {
            const existingUrls = new Set(prev.map((m) => m.url));
            const newItems = catResult.movies.filter(
              (m) => !existingUrls.has(m.url),
            );
            return [...prev, ...newItems];
          });
        }
        setPage(catResult.page);
        setTotalPages(catResult.totalPages);
      } catch (err) {
        console.error("Error fetching category movies:", err);
      } finally {
        setLoading(false);
        setLoadingMore(false);
        setRefreshing(false);
      }
    },
    [],
  );

  useEffect(() => {
    fetchMovies(selectedCategory, 1);
  }, [selectedCategory, fetchMovies]);

  const onRefresh = () => {
    setRefreshing(true);
    if (Platform.OS !== "web") {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
    }
    fetchMovies(selectedCategory, 1, true);
  };

  const onLoadMore = () => {
    if (loading || loadingMore || page >= totalPages) return;
    setLoadingMore(true);
    fetchMovies(selectedCategory, page + 1);
  };

  // Top 5 spotlight billboard movies
  const spotlightMovies = useMemo(() => {
    return movies.slice(0, 5);
  }, [movies]);

  // Main grid items (items after spotlight or remaining items)
  const gridMovies = useMemo(() => {
    return movies.length > 5 ? movies.slice(5) : movies;
  }, [movies]);

  const handleSelectCategory = useCallback((cat: SiteCategory) => {
    setSelectedCategory((prev) => {
      if (prev.slug !== cat.slug) {
        if (Platform.OS !== "web") {
          Haptics.selectionAsync();
        }
        setPage(1);
        return cat;
      }
      return prev;
    });
  }, []);

  const navigateToMovie = useCallback(
    (movie: Movie) => {
      if (Platform.OS !== "web") Haptics.selectionAsync();
      router.push({
        pathname: "/detail",
        params: {
          url: movie.url,
          title: movie.title,
          thumbnail: movie.thumbnail || "",
        },
      });
    },
    [router],
  );

  const handleSeeAllTrending = useCallback(() => {
    const trendingCat = categories.find((c) => c.slug === "trending");
    if (trendingCat) handleSelectCategory(trendingCat);
  }, [categories, handleSelectCategory]);

  // Apple TV Top Header Bar
  const renderHeader = () => (
    <View style={[styles.header, { backgroundColor: colors.background }]}>
      <View style={styles.topBar}>
        <View style={styles.logoRow}>
          <Text style={[styles.brandTitle, { color: colors.text }]}>
            hz
            <Text style={{ color: colors.primary, fontStyle: "italic" }}>
              tv
            </Text>
            <Text style={{ color: colors.primary, fontWeight: "800" }}>+</Text>
          </Text>
          <View
            style={[
              styles.applePill,
              {
                backgroundColor: colors.primaryAlpha,
                borderColor: colors.primary,
              },
            ]}
          >
            <Text style={[styles.applePillText, { color: colors.primary }]}>
              ORIGINAL
            </Text>
          </View>
        </View>

        <IncognitoButton size="small" />
      </View>

      {/* Apple TV Filter Pills */}
      <ScrollView
        horizontal
        showsHorizontalScrollIndicator={false}
        contentContainerStyle={styles.categoryScroll}
      >
        {categories.map((cat) => {
          const isSelected = selectedCategory.slug === cat.slug;
          return (
            <TouchableOpacity
              key={cat.slug}
              activeOpacity={0.8}
              onPress={() => handleSelectCategory(cat)}
            >
              {isSelected ? (
                <View
                  style={[
                    styles.activePill,
                    { backgroundColor: colors.primary },
                  ]}
                >
                  <Text style={[styles.activePillText, { color: "#FFFFFF" }]}>
                    {cat.label}
                  </Text>
                </View>
              ) : (
                <View
                  style={[
                    styles.inactivePill,
                    {
                      backgroundColor: colors.card,
                      borderColor: colors.cardBorder,
                    },
                  ]}
                >
                  <Text
                    style={[
                      styles.inactivePillText,
                      { color: colors.textSecondary },
                    ]}
                  >
                    {cat.label}
                  </Text>
                </View>
              )}
            </TouchableOpacity>
          );
        })}
      </ScrollView>
    </View>
  );

  // List Header combining Billboard, Continue Watching, and Trending Shelf
  const listHeader = useMemo(
    () => (
      <View style={styles.listHeaderWrapper}>
        <BillboardCarousel
          movies={spotlightMovies}
          onSelectMovie={navigateToMovie}
        />
        {continueWatching.length > 0 ? (
          <ContinueWatchingShelf
            items={continueWatching}
            onSelectMovie={navigateToMovie}
            onRemoveItem={handleRemoveContinueWatching}
            onClearAll={handleClearAllContinueWatching}
          />
        ) : null}
        {selectedCategory.slug === "video" ? (
          <TrendingShelf
            movies={
              trendingMovies.length > 0 ? trendingMovies : movies.slice(0, 10)
            }
            onSeeAll={handleSeeAllTrending}
          />
        ) : null}
        <View style={styles.shelfHeaderMain}>
          <Text style={[styles.mainSectionTitle, { color: colors.text }]}>
            {selectedCategory.label}
          </Text>
          <Text style={[styles.shelfSubtitle, { color: colors.textSecondary }]}>
            Cập nhật liên tục độ nét cao
          </Text>
        </View>
      </View>
    ),
    [
      spotlightMovies,
      navigateToMovie,
      continueWatching,
      handleRemoveContinueWatching,
      handleClearAllContinueWatching,
      selectedCategory.slug,
      selectedCategory.label,
      trendingMovies,
      movies,
      handleSeeAllTrending,
      colors,
    ],
  );

  return (
    <SafeAreaView
      style={[styles.container, { backgroundColor: colors.background }]}
      edges={["top", "left", "right"]}
    >
      {renderHeader()}

      {loading ? (
        <View style={styles.centerBox}>
          <ActivityIndicator size="large" color={colors.primary} />
          <Text
            style={[styles.centerLoadingText, { color: colors.textSecondary }]}
          >
            Khám phá kho phim Apple TV...
          </Text>
        </View>
      ) : movies.length === 0 ? (
        <View style={styles.centerBox}>
          <Ionicons name="film-outline" size={56} color={colors.textMuted} />
          <Text style={[styles.emptyTitle, { color: colors.text }]}>
            Chưa có nội dung
          </Text>
          <TouchableOpacity
            style={[styles.retryBtn, { backgroundColor: colors.primary }]}
            onPress={onRefresh}
          >
            <Text style={styles.retryBtnText}>Tải lại</Text>
          </TouchableOpacity>
        </View>
      ) : (
        <FlatList
          data={gridMovies}
          keyExtractor={(item, index) => `${item.url}-${index}`}
          numColumns={2}
          columnWrapperStyle={styles.columnWrapper}
          contentContainerStyle={styles.listContent}
          ListHeaderComponent={listHeader}
          renderItem={({ item }) => <MovieCard movie={item} numColumns={2} />}
          onEndReached={onLoadMore}
          onEndReachedThreshold={0.5}
          refreshControl={
            <RefreshControl
              refreshing={refreshing}
              onRefresh={onRefresh}
              tintColor={colors.primary}
            />
          }
          ListFooterComponent={
            loadingMore ? (
              <View style={styles.footerLoader}>
                <ActivityIndicator size="small" color={colors.primary} />
              </View>
            ) : null
          }
        />
      )}
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  header: {
    paddingHorizontal: 16,
    paddingTop: 8,
    paddingBottom: 10,
  },
  topBar: {
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "center",
    marginBottom: 12,
  },
  logoRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
  },
  brandTitle: {
    fontSize: 24,
    fontWeight: "900",
    color: "#FFFFFF",
    letterSpacing: -0.5,
  },
  brandAccent: {
    color: "#FF2E74",
    fontStyle: "italic",
  },
  brandPlus: {
    color: "#00E5FF",
    fontSize: 18,
    fontWeight: "800",
  },
  applePill: {
    backgroundColor: "rgba(255, 255, 255, 0.12)",
    paddingHorizontal: 6,
    paddingVertical: 2,
    borderRadius: 4,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.1)",
  },
  applePillText: {
    color: "#D4D7E2",
    fontSize: 9,
    fontWeight: "800",
    letterSpacing: 0.5,
  },
  actionButtons: {
    flexDirection: "row",
    alignItems: "center",
  },
  headerButtonHost: {
    width: 44,
    height: 44,
    justifyContent: "center",
    alignItems: "center",
  },
  iconCircle: {
    width: 38,
    height: 38,
    borderRadius: 19,
    backgroundColor: "rgba(255, 255, 255, 0.08)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.1)",
    justifyContent: "center",
    alignItems: "center",
  },
  categoryScroll: {
    gap: 8,
    paddingVertical: 2,
  },
  activePill: {
    paddingHorizontal: 16,
    paddingVertical: 8,
    borderRadius: 18,
    backgroundColor: "#FFFFFF",
  },
  activePillText: {
    color: "#08090C",
    fontSize: 13,
    fontWeight: "700",
  },
  inactivePill: {
    paddingHorizontal: 16,
    paddingVertical: 8,
    borderRadius: 18,
    backgroundColor: "rgba(255, 255, 255, 0.07)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.06)",
  },
  inactivePillText: {
    color: "#8E92A2",
    fontSize: 13,
    fontWeight: "600",
  },
  billboardSection: {
    marginBottom: 22,
    marginTop: 4,
  },
  billboardSlideWrapper: {
    width: SCREEN_WIDTH,
    alignItems: "center",
    justifyContent: "center",
  },
  billboardCard: {
    width: BILLBOARD_WIDTH,
    height: BILLBOARD_HEIGHT,
    borderRadius: 24,
    overflow: "hidden",
    position: "relative",
    shadowColor: "#000",
    shadowOffset: { width: 0, height: 12 },
    shadowOpacity: 0.4,
    shadowRadius: 18,
    elevation: 8,
  },
  billboardImage: {
    width: "100%",
    height: "100%",
  },
  billboardTopVignette: {
    position: "absolute",
    top: 0,
    left: 0,
    right: 0,
    height: 80,
    zIndex: 1,
  },
  billboardOverlay: {
    position: "absolute",
    left: 0,
    right: 0,
    bottom: 0,
    height: "80%",
    zIndex: 2,
  },
  billboardTopBar: {
    position: "absolute",
    top: 14,
    left: 14,
    right: 14,
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    zIndex: 10,
  },
  topBadgeRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
  },
  featuredBadge: {
    flexDirection: "row",
    alignItems: "center",
    gap: 4,
    paddingHorizontal: 9,
    paddingVertical: 4,
    borderRadius: 8,
    borderWidth: 1,
  },
  featuredBadgeText: {
    fontSize: 10,
    fontWeight: "900",
    letterSpacing: 0.6,
  },
  codeBadge: {
    backgroundColor: "rgba(0, 0, 0, 0.55)",
    paddingHorizontal: 8,
    paddingVertical: 4,
    borderRadius: 8,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.22)",
  },
  codeText: {
    color: "#FFFFFF",
    fontSize: 10,
    fontWeight: "800",
    letterSpacing: 0.4,
  },
  favButton: {
    width: 36,
    height: 36,
    borderRadius: 18,
    alignItems: "center",
    justifyContent: "center",
    backgroundColor: "rgba(0, 0, 0, 0.5)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.22)",
  },
  favButtonActive: {
    backgroundColor: "rgba(255, 46, 116, 0.25)",
    borderColor: "rgba(255, 46, 116, 0.6)",
  },
  billboardContent: {
    position: "absolute",
    bottom: 16,
    left: 16,
    right: 16,
    gap: 8,
    zIndex: 10,
  },
  billboardMetaRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
  },
  vietsubBadge: {
    flexDirection: "row",
    alignItems: "center",
    gap: 4,
    backgroundColor: "rgba(255, 184, 0, 0.18)",
    borderWidth: 1,
    borderColor: "#FFB800",
    paddingHorizontal: 7,
    paddingVertical: 2.5,
    borderRadius: 6,
  },
  vietsubText: {
    color: "#FFB800",
    fontSize: 9.5,
    fontWeight: "900",
    letterSpacing: 0.5,
  },
  hdBadge: {
    backgroundColor: "rgba(255, 255, 255, 0.16)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.22)",
    paddingHorizontal: 7,
    paddingVertical: 2.5,
    borderRadius: 6,
  },
  hdText: {
    color: "#FFFFFF",
    fontSize: 9.5,
    fontWeight: "800",
    letterSpacing: 0.3,
  },
  durationBadge: {
    flexDirection: "row",
    alignItems: "center",
    gap: 4,
    backgroundColor: "rgba(255, 255, 255, 0.1)",
    paddingHorizontal: 7,
    paddingVertical: 2.5,
    borderRadius: 6,
  },
  durationText: {
    color: "rgba(255, 255, 255, 0.85)",
    fontSize: 9.5,
    fontWeight: "700",
  },
  billboardTitle: {
    color: "#FFFFFF",
    fontSize: 18,
    fontWeight: "800",
    lineHeight: 24,
    letterSpacing: -0.3,
    textShadowColor: "rgba(0, 0, 0, 0.8)",
    textShadowOffset: { width: 0, height: 1 },
    textShadowRadius: 3,
  },
  billboardBtnRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 10,
    marginTop: 4,
  },
  playButton: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
    gap: 6,
    paddingHorizontal: 22,
    paddingVertical: 10,
    borderRadius: 22,
    shadowOffset: { width: 0, height: 4 },
    shadowOpacity: 0.35,
    shadowRadius: 8,
    elevation: 4,
  },
  playButtonText: {
    color: "#FFFFFF",
    fontSize: 13.5,
    fontWeight: "800",
  },
  infoButton: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
    gap: 6,
    backgroundColor: "rgba(255, 255, 255, 0.16)",
    paddingHorizontal: 16,
    paddingVertical: 10,
    borderRadius: 22,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.22)",
  },
  infoButtonText: {
    color: "#FFFFFF",
    fontSize: 13.5,
    fontWeight: "700",
  },
  paginationRow: {
    flexDirection: "row",
    justifyContent: "center",
    alignItems: "center",
    gap: 6,
    marginTop: 14,
  },
  dot: {
    height: 5,
    borderRadius: 3,
  },
  activeDot: {
    width: 22,
  },
  inactiveDot: {
    width: 6,
  },
  shelfContainer: {
    marginBottom: 24,
  },
  shelfHeader: {
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "flex-end",
    paddingHorizontal: 16,
    marginBottom: 12,
  },
  shelfTitle: {
    fontSize: 19,
    fontWeight: "800",
    color: "#FFFFFF",
    letterSpacing: -0.4,
  },
  shelfSubtitle: {
    fontSize: 12,
    fontWeight: "500",
    color: "#8E92A2",
    marginTop: 2,
  },
  seeAllBtn: {
    flexDirection: "row",
    alignItems: "center",
    gap: 2,
  },
  seeAllText: {
    fontSize: 13,
    fontWeight: "700",
    color: "#FF2E74",
  },
  shelfScroll: {
    paddingHorizontal: 16,
    gap: 12,
  },
  shelfCard: {
    marginRight: 0,
    marginBottom: 0,
  },
  listHeaderWrapper: {
    paddingBottom: 8,
  },
  shelfHeaderMain: {
    paddingHorizontal: 16,
    marginBottom: 12,
  },
  mainSectionTitle: {
    fontSize: 19,
    fontWeight: "800",
    color: "#FFFFFF",
    letterSpacing: -0.4,
  },
  listContent: {
    paddingBottom: 110,
  },
  columnWrapper: {
    justifyContent: "space-between",
    paddingHorizontal: 16,
  },
  centerBox: {
    flex: 1,
    justifyContent: "center",
    alignItems: "center",
    gap: 12,
  },
  centerLoadingText: {
    color: "#8E92A2",
    fontSize: 14,
    fontWeight: "500",
  },
  emptyTitle: {
    color: "#8E92A2",
    fontSize: 15,
  },
  retryBtn: {
    paddingHorizontal: 20,
    paddingVertical: 10,
    backgroundColor: "#FF2E74",
    borderRadius: 22,
  },
  retryBtnText: {
    color: "#FFFFFF",
    fontWeight: "700",
  },
  footerLoader: {
    paddingVertical: 20,
    alignItems: "center",
  },
  continueTitleRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
  },
  continueCardContainer: {
    width: CONTINUE_CARD_WIDTH,
  },
  continueThumbCard: {
    width: CONTINUE_CARD_WIDTH,
    height: CONTINUE_CARD_HEIGHT,
    borderRadius: 14,
    overflow: "hidden",
    position: "relative",
    borderWidth: 1,
  },
  continueThumbImage: {
    width: "100%",
    height: "100%",
  },
  continueThumbOverlay: {
    position: "absolute",
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
  },
  continuePlayCircle: {
    position: "absolute",
    top: "50%",
    left: "50%",
    transform: [{ translateX: -19 }, { translateY: -19 }],
    width: 38,
    height: 38,
    borderRadius: 19,
    backgroundColor: "rgba(0, 0, 0, 0.5)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.3)",
    justifyContent: "center",
    alignItems: "center",
  },
  continueCloseBtn: {
    position: "absolute",
    top: 8,
    right: 8,
    width: 24,
    height: 24,
    borderRadius: 12,
    backgroundColor: "rgba(0, 0, 0, 0.55)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.2)",
    justifyContent: "center",
    alignItems: "center",
  },
  continueProgressTrack: {
    position: "absolute",
    bottom: 0,
    left: 0,
    right: 0,
    height: 3.5,
    backgroundColor: "rgba(255, 255, 255, 0.28)",
  },
  continueProgressFill: {
    height: "100%",
  },
  continueMetaInfo: {
    marginTop: 8,
    gap: 3,
  },
  continueTimeRow: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
  },
  continueRemainingText: {
    fontSize: 11,
    fontWeight: "700",
  },
  continueCodeText: {
    fontSize: 10,
    fontWeight: "600",
    textTransform: "uppercase",
  },
  continueMovieTitle: {
    fontSize: 13,
    fontWeight: "700",
    lineHeight: 18,
  },
  clearAllLinkText: {
    fontSize: 12,
    fontWeight: "600",
  },
});
