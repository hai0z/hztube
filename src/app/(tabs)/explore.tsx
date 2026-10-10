/* eslint-disable react-hooks/set-state-in-effect */
import { MovieCard } from "@/components/movie-card";
import { IncognitoButton } from "@/components/incognito-button";
import { javhdz } from "@/services/javhdz";
import { StorageService } from "@/services/storage";
import { Movie, TrendingTag } from "@/services/types";
import { Ionicons } from "@expo/vector-icons";
import * as Haptics from "expo-haptics";
import { Image } from "expo-image";
import { LinearGradient } from "expo-linear-gradient";
import { Link, useRouter } from "expo-router";
import { useAppTheme } from "@/context/theme-context";
import React, {
  useCallback,
  useEffect,
  useMemo,
  useRef,
  useState,
} from "react";
import {
  ActivityIndicator,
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

const POPULAR_GENRES = [
  {
    name: "Không che",
    icon: "flame",
    color: "#FF2E74",
    subtitle: "Uncensored",
  },
  {
    name: "Censored",
    icon: "shield-checkmark",
    color: "#00E5FF",
    subtitle: "Phổ biến",
  },
  { name: "Beauty", icon: "heart", color: "#FFB800", subtitle: "Gái xinh" },
];

const POPULAR_ACTORS = [
  "Megami Jun",
  "Yua Mikami",
  "Eimi Fukada",
  "Karen Kaede",
  "Arina Hashimoto",
  "Riri Nanatsumori",
  "SSIS",
  "MIDE",
  "IPX",
  "JUL",
];

// Isolated, memoized ExploreSlideItem so each slide can manage its favorite state & badges independently
const ExploreSlideItem = React.memo<{
  movie: Movie;
  tagLabel: string;
  tagIcon: keyof typeof Ionicons.glyphMap;
  onSelectMovie: (movie: Movie) => void;
}>(function ExploreSlideItem({ movie, tagLabel, tagIcon, onSelectMovie }) {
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
    if (titleUpper.includes("FHD") || titleUpper.includes("1080P")) return "FHD";
    if (movie.ribbon && !isVietsub) return movie.ribbon.toUpperCase();
    return "HD";
  }, [movie.title, movie.ribbon, isVietsub]);

  const billboardCardStyle = StyleSheet.flatten([
    styles.billboardCard,
    {
      backgroundColor: isDark ? "#12141C" : colors.card,
      borderColor: isDark ? "rgba(255, 255, 255, 0.12)" : colors.cardBorder,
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
              <Ionicons
                name={tagIcon}
                size={11}
                color={colors.primary}
              />
              <Text
                style={[
                  styles.featuredBadgeText,
                  { color: colors.primary },
                ]}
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
                <Ionicons name="chatbubble-ellipses" size={10} color="#FFB800" />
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

// Isolated, memoized ExploreBillboard so auto-play and swipe updates never re-render parent or cause responder cancellations
const ExploreBillboard = React.memo<{
  movies: Movie[];
  onSelectMovie: (movie: Movie) => void;
}>(function ExploreBillboard({ movies, onSelectMovie }) {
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
          <ExploreSlideItem
            key={`${movie.url}-${idx}`}
            movie={movie}
            tagLabel="KHÁM PHÁ"
            tagIcon="compass"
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

export default function ExploreScreen() {
  const router = useRouter();
  const { colors } = useAppTheme();
  const [movies, setMovies] = useState<Movie[]>([]);
  const [trendingTags, setTrendingTags] = useState<TrendingTag[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [refreshing, setRefreshing] = useState<boolean>(false);

  const fetchExploreData = useCallback(async (isRefresh = false) => {
    if (!isRefresh) setLoading(true);
    try {
      const [random, tags] = await Promise.allSettled([
        javhdz.getRandomMovies(),
        javhdz.getTrendingTags(),
      ]);

      if (tags.status === "fulfilled" && tags.value.length > 0) {
        setTrendingTags(tags.value);
      }

      if (random.status === "fulfilled" && random.value.length > 0) {
        setMovies(random.value);
      } else {
        const trending = await javhdz.crawlCategory("/trending/", 1);
        setMovies(trending.movies);
      }
    } catch {
      const fallback = await javhdz.crawlCategory("/video/", 1);
      setMovies(fallback.movies);
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  }, []);

  useEffect(() => {
    fetchExploreData();
  }, [fetchExploreData]);

  const onRefresh = useCallback(() => {
    setRefreshing(true);
    if (Platform.OS !== "web") {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
    }
    fetchExploreData(true);
  }, [fetchExploreData]);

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

  // Top 5 spotlight billboard movies
  const spotlightMovies = useMemo(() => {
    return movies.slice(0, 5);
  }, [movies]);

  // Main grid items
  const gridMovies = useMemo(() => {
    return movies.length > 5 ? movies.slice(5) : movies;
  }, [movies]);

  // Header and curated shelves inside ListHeaderComponent (memoized to prevent gesture cancels)
  const listHeader = useMemo(
    () => (
      <View style={styles.listHeaderWrapper}>
        {/* Apple TV Header Bar */}
        <View style={styles.header}>
          <View style={styles.titleRow}>
            <View style={styles.brandRow}>
              <Text style={[styles.headerTitle, { color: colors.text }]}>
                hz<Text style={{ color: colors.primary }}>tv</Text>
                <Text style={{ color: colors.primary }}>+</Text>
              </Text>
              <View style={[styles.explorePill, { backgroundColor: colors.primaryAlpha, borderColor: colors.primary }]}>
                <Text style={[styles.explorePillText, { color: colors.primary }]}>KHÁM PHÁ</Text>
              </View>
            </View>

            <View style={{ flexDirection: "row", alignItems: "center", gap: 8 }}>
              <IncognitoButton size="small" showLabel={false} />
              <TouchableOpacity
                style={styles.diceBtn}
                onPress={onRefresh}
                activeOpacity={0.8}
              >
                <LinearGradient
                  colors={[colors.primary, "#FF5E3A"]}
                  start={{ x: 0, y: 0 }}
                  end={{ x: 1, y: 0 }}
                  style={styles.diceGradient}
                >
                  <Ionicons name="dice-outline" size={15} color="#FFFFFF" />
                  <Text style={styles.diceText}>Đổi mới</Text>
                </LinearGradient>
              </TouchableOpacity>
            </View>
          </View>

          {/* Categories Quick Glass Grid */}
          <View style={styles.genreRow}>
            {POPULAR_GENRES.map((g, idx) => (
              <TouchableOpacity
                key={idx}
                style={[styles.genreCard, { backgroundColor: colors.card, borderColor: colors.cardBorder }]}
                activeOpacity={0.8}
                onPress={() => {
                  if (Platform.OS !== "web") Haptics.selectionAsync();
                  router.push({
                    pathname: "/search",
                    params: { query: g.name },
                  });
                }}
              >
                <View
                  style={[
                    styles.genreIconWrap,
                    { backgroundColor: `${g.color}25` },
                  ]}
                >
                  <Ionicons name={g.icon as any} size={18} color={g.color} />
                </View>
                <Text style={[styles.genreName, { color: colors.text }]}>{g.name}</Text>
                <Text style={[styles.genreSub, { color: colors.textSecondary }]}>{g.subtitle}</Text>
              </TouchableOpacity>
            ))}
          </View>

          {/* Hot Stars / Tags Shelf */}
          <View style={styles.actorHeaderRow}>
            <Text style={[styles.sectionHeading, { color: colors.text }]}>
              Diễn viên & Thẻ thịnh hành
            </Text>
          </View>
          <ScrollView
            horizontal
            showsHorizontalScrollIndicator={false}
            nestedScrollEnabled={true}
            contentContainerStyle={styles.tagScroll}
          >
            {(trendingTags.length > 0
              ? trendingTags
              : POPULAR_ACTORS.map((a) => ({ name: a, slug: a }))
            ).map((item, idx) => (
              <TouchableOpacity
                key={`${item.slug}-${idx}`}
                style={[
                  styles.tagPill,
                  {
                    backgroundColor: colors.card,
                    borderColor: colors.cardBorder,
                  },
                ]}
                activeOpacity={0.8}
                onPress={() => {
                  if (Platform.OS !== "web") Haptics.selectionAsync();
                  router.push({
                    pathname: "/tag",
                    params: { tag: item.name, tagSlug: item.slug },
                  });
                }}
              >
                <Text
                  style={[
                    styles.tagPillText,
                    { color: colors.textSecondary },
                  ]}
                >
                  #{item.name}
                </Text>
              </TouchableOpacity>
            ))}
          </ScrollView>
        </View>

        {/* Apple TV Billboard Carousel */}
        <ExploreBillboard
          movies={spotlightMovies}
          onSelectMovie={navigateToMovie}
        />

        {/* Main Section Header */}
        <View style={styles.shelfHeaderMain}>
          <Text style={[styles.mainSectionTitle, { color: colors.text }]}>Bộ Sưu Tập Đề Xuất</Text>
          <Text style={[styles.shelfSubtitle, { color: colors.textSecondary }]}>Được làm mới ngẫu nhiên</Text>
        </View>
      </View>
    ),
    [spotlightMovies, navigateToMovie, onRefresh, router, colors, trendingTags],
  );

  return (
    <SafeAreaView style={[styles.container, { backgroundColor: colors.background }]} edges={["top", "left", "right"]}>
      {loading ? (
        <View style={styles.centerBox}>
          <ActivityIndicator size="large" color={colors.primary} />
          <Text style={[styles.loadingText, { color: colors.textSecondary }]}>Khám phá kho phim Apple TV...</Text>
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
          refreshControl={
            <RefreshControl
              refreshing={refreshing}
              onRefresh={onRefresh}
              tintColor={colors.primary}
            />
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
  listHeaderWrapper: {
    paddingBottom: 8,
  },
  header: {
    paddingHorizontal: 16,
    paddingTop: 8,
    paddingBottom: 14,
  },
  titleRow: {
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "center",
    marginBottom: 16,
  },
  brandRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
  },
  headerTitle: {
    color: "#FFFFFF",
    fontSize: 24,
    fontWeight: "900",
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
  explorePill: {
    backgroundColor: "rgba(255, 255, 255, 0.12)",
    paddingHorizontal: 7,
    paddingVertical: 2,
    borderRadius: 4,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.1)",
  },
  explorePillText: {
    color: "#D4D7E2",
    fontSize: 9,
    fontWeight: "800",
    letterSpacing: 0.5,
  },
  diceBtn: {
    borderRadius: 20,
    overflow: "hidden",
    shadowColor: "#FF2E74",
    shadowOpacity: 0.4,
    shadowRadius: 8,
    elevation: 3,
  },
  diceGradient: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    paddingHorizontal: 14,
    paddingVertical: 7,
  },
  diceText: {
    color: "#FFFFFF",
    fontSize: 12,
    fontWeight: "800",
  },
  genreRow: {
    flexDirection: "row",
    gap: 10,
    marginBottom: 16,
  },
  genreCard: {
    flex: 1,
    backgroundColor: "#12141A",
    borderRadius: 16,
    paddingVertical: 12,
    paddingHorizontal: 4,
    alignItems: "center",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.08)",
    gap: 4,
  },
  genreIconWrap: {
    width: 36,
    height: 36,
    borderRadius: 18,
    justifyContent: "center",
    alignItems: "center",
    marginBottom: 2,
  },
  genreName: {
    color: "#FFFFFF",
    fontSize: 12,
    fontWeight: "700",
  },
  genreSub: {
    color: "#8E92A2",
    fontSize: 10,
    fontWeight: "500",
  },
  actorHeaderRow: {
    marginBottom: 10,
  },
  sectionHeading: {
    color: "#8E92A2",
    fontSize: 12,
    fontWeight: "700",
    textTransform: "uppercase",
    letterSpacing: 0.5,
  },
  tagScroll: {
    gap: 8,
    paddingVertical: 2,
  },
  tagPill: {
    backgroundColor: "rgba(255, 255, 255, 0.06)",
    paddingHorizontal: 14,
    paddingVertical: 7,
    borderRadius: 16,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.1)",
  },
  tagPillText: {
    color: "#E0E2EC",
    fontSize: 12,
    fontWeight: "700",
  },
  billboardSection: {
    marginBottom: 22,
    marginTop: 6,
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
  shelfSubtitle: {
    fontSize: 12,
    fontWeight: "500",
    color: "#8E92A2",
    marginTop: 2,
  },
  centerBox: {
    flex: 1,
    justifyContent: "center",
    alignItems: "center",
    gap: 12,
  },
  loadingText: {
    color: "#8E92A2",
    fontSize: 14,
    fontWeight: "500",
  },
  listContent: {
    paddingBottom: 110,
  },
  columnWrapper: {
    justifyContent: "space-between",
    paddingHorizontal: 16,
  },
});
