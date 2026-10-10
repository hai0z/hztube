/* eslint-disable react-hooks/set-state-in-effect */
import { MovieCard } from "@/components/movie-card";
import { useAppTheme } from "@/context/theme-context";
import { javhdz } from "@/services/javhdz";
import { StorageService } from "@/services/storage";
import { Movie, TrendingTag } from "@/services/types";
import { Ionicons } from "@expo/vector-icons";
import * as Haptics from "expo-haptics";
import { useFocusEffect, useLocalSearchParams, useRouter } from "expo-router";
import { SymbolView } from "expo-symbols";
import { useCallback, useEffect, useState } from "react";
import {
  ActivityIndicator,
  FlatList,
  Keyboard,
  Platform,
  RefreshControl,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  TouchableOpacity,
  View,
} from "react-native";
import { SafeAreaView } from "react-native-safe-area-context";

const POPULAR_CODES = ["SSIS", "MIDE", "IPX", "STARS", "JUL", "MIDV", "PRED"];
const POPULAR_TOPICS = ["Không che", "Vietsub", "4K", "Beauty"];

export default function SearchScreen() {
  const router = useRouter();
  const { colors } = useAppTheme();
  const searchParams = useLocalSearchParams<{ query?: string }>();
  const [keyword, setKeyword] = useState<string>(searchParams.query || "");
  const [movies, setMovies] = useState<Movie[]>([]);
  const [loading, setLoading] = useState<boolean>(false);
  const [hasSearched, setHasSearched] = useState<boolean>(false);
  const [page, setPage] = useState<number>(1);
  const [totalPages, setTotalPages] = useState<number>(1);
  const [loadingMore, setLoadingMore] = useState<boolean>(false);
  const [recentSearches, setRecentSearches] = useState<string[]>([]);
  const [trendingTags, setTrendingTags] = useState<TrendingTag[]>([]);
  const [loadingTags, setLoadingTags] = useState<boolean>(true);
  const [refreshing, setRefreshing] = useState<boolean>(false);

  // Load recent searches and trending tags (with optional force refresh)
  const fetchTrendingTags = useCallback(async (force = false) => {
    if (force) {
      setRefreshing(true);
      if (Platform.OS !== "web") {
        Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
      }
    } else {
      setLoadingTags(true);
    }
    try {
      const [recent, tags] = await Promise.all([
        StorageService.getRecentSearches(),
        javhdz.getTrendingTags(force),
      ]);
      setRecentSearches(recent);
      setTrendingTags(tags);
    } catch (err) {
      console.warn("Failed to fetch trending tags:", err);
    } finally {
      setLoadingTags(false);
      setRefreshing(false);
    }
  }, []);

  useEffect(() => {
    fetchTrendingTags(false);
  }, [fetchTrendingTags]);

  useFocusEffect(
    useCallback(() => {
      StorageService.getRecentSearches().then(setRecentSearches);
    }, []),
  );

  const handleSearch = useCallback(
    async (term?: string) => {
      const query = (term ?? keyword).trim();
      if (!query) return;
      if (Platform.OS !== "web") Haptics.selectionAsync();
      Keyboard.dismiss();
      setKeyword(query);
      setLoading(true);
      setHasSearched(true);

      // Save to recent searches
      await StorageService.addRecentSearch(query);
      StorageService.getRecentSearches().then(setRecentSearches);

      try {
        const res = await javhdz.searchMovies(query, 1);
        setMovies(res.movies);
        setPage(res.page);
        setTotalPages(res.totalPages);
      } catch (err) {
        console.error("Error during search:", err);
      } finally {
        setLoading(false);
      }
    },
    [keyword],
  );

  useEffect(() => {
    if (searchParams.query) {
      handleSearch(searchParams.query);
    }
  }, [searchParams.query, handleSearch]);

  const handleClearRecent = async () => {
    if (Platform.OS !== "web")
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
    await StorageService.clearRecentSearches();
    setRecentSearches([]);
  };

  const handleResetSearch = () => {
    if (Platform.OS !== "web") Haptics.selectionAsync();
    setKeyword("");
    setHasSearched(false);
    setMovies([]);
    setPage(1);
    setTotalPages(1);
  };

  const handleChangeText = (text: string) => {
    setKeyword(text);
    if (!text.trim() && hasSearched) {
      setHasSearched(false);
      setMovies([]);
      setPage(1);
      setTotalPages(1);
    }
  };

  const handleLoadMore = async () => {
    if (loading || loadingMore || page >= totalPages) return;
    setLoadingMore(true);
    try {
      const res = await javhdz.searchMovies(keyword, page + 1);
      setMovies((prev) => {
        const existing = new Set(prev.map((m) => m.url));
        const added = res.movies.filter((m) => !existing.has(m.url));
        return [...prev, ...added];
      });
      setPage(res.page);
      setTotalPages(res.totalPages);
    } catch (err) {
      console.error("Error loading more search:", err);
    } finally {
      setLoadingMore(false);
    }
  };

  return (
    <SafeAreaView
      style={[styles.container, { backgroundColor: colors.background }]}
      edges={["top", "left", "right"]}
    >
      {/* Search Header Bar */}
      <View style={styles.header}>
        {router.canGoBack() ? (
          <TouchableOpacity
            style={[
              styles.iconCircle,
              { backgroundColor: colors.card, borderColor: colors.cardBorder },
            ]}
            onPress={() => router.back()}
            activeOpacity={0.7}
          >
            <Ionicons name="chevron-back" size={22} color={colors.text} />
          </TouchableOpacity>
        ) : null}

        <View
          style={[
            styles.searchBar,
            { backgroundColor: colors.card, borderColor: colors.cardBorder },
          ]}
        >
          <Ionicons name="search" size={17} color={colors.primary} />
          <TextInput
            style={[styles.input, { color: colors.text }]}
            placeholder="Tìm theo mã phim, diễn viên..."
            placeholderTextColor={colors.textMuted}
            selectionColor={colors.primary}
            value={keyword}
            onChangeText={handleChangeText}
            returnKeyType="search"
            onSubmitEditing={() => handleSearch()}
            autoFocus={!searchParams.query}
          />
          {keyword.length > 0 ? (
            <TouchableOpacity
              onPress={handleResetSearch}
              hitSlop={{ top: 10, bottom: 10, left: 10, right: 10 }}
            >
              <Ionicons
                name="close-circle"
                size={18}
                color={colors.textSecondary}
              />
            </TouchableOpacity>
          ) : null}
        </View>

        <TouchableOpacity
          style={[styles.searchBtn, { backgroundColor: colors.primary }]}
          onPress={() => handleSearch()}
          activeOpacity={0.85}
        >
          <Text style={styles.searchBtnText}>Tìm</Text>
        </TouchableOpacity>
      </View>

      {/* When no search submitted: Show Discovery & History Hub */}
      {!hasSearched ? (
        <ScrollView
          style={styles.hubContainer}
          contentContainerStyle={styles.hubContent}
          showsVerticalScrollIndicator={false}
          keyboardShouldPersistTaps="handled"
          refreshControl={
            <RefreshControl
              refreshing={refreshing}
              onRefresh={() => fetchTrendingTags(true)}
              tintColor={colors.primary}
              colors={[colors.primary]}
            />
          }
        >
          {/* Recent Searches */}
          {recentSearches.length > 0 ? (
            <View style={styles.sectionBlock}>
              <View style={styles.sectionHeaderRow}>
                <View style={styles.sectionTitleGroup}>
                  <Ionicons
                    name="time-outline"
                    size={15}
                    color={colors.primary}
                  />
                  <Text style={[styles.sectionHeading, { color: colors.text }]}>
                    Tìm kiếm gần đây
                  </Text>
                </View>
                <TouchableOpacity
                  onPress={handleClearRecent}
                  activeOpacity={0.7}
                >
                  <Text
                    style={[styles.clearLinkText, { color: colors.primary }]}
                  >
                    Xóa lịch sử
                  </Text>
                </TouchableOpacity>
              </View>
              <View style={styles.chipWrap}>
                {recentSearches.map((item, idx) => (
                  <TouchableOpacity
                    key={idx}
                    style={[
                      styles.recentChip,
                      {
                        backgroundColor: colors.card,
                        borderColor: colors.cardBorder,
                      },
                    ]}
                    activeOpacity={0.75}
                    onPress={() => handleSearch(item)}
                  >
                    <Ionicons
                      name="time"
                      size={12}
                      color={colors.textSecondary}
                    />
                    <Text
                      style={[styles.recentChipText, { color: colors.text }]}
                    >
                      {item}
                    </Text>
                  </TouchableOpacity>
                ))}
              </View>
            </View>
          ) : null}

          {/* Trending Tags from Website / Từ khóa nổi bật */}
          <View style={styles.sectionBlock}>
            <View style={styles.sectionHeaderRow}>
              <View style={styles.sectionTitleGroup}>
                <Ionicons name="flame" size={16} color={colors.primary} />
                <Text style={[styles.sectionHeading, { color: colors.text }]}>
                  Từ khóa nổi bật
                </Text>
                <View
                  style={[
                    styles.hotBadge,
                    { backgroundColor: colors.primaryAlpha },
                  ]}
                >
                  <Text style={[styles.hotBadgeText, { color: colors.primary }]}>
                    HOT
                  </Text>
                </View>
              </View>

              <TouchableOpacity
                style={styles.refreshTagsBtn}
                onPress={() => fetchTrendingTags(true)}
                activeOpacity={0.7}
                disabled={refreshing || loadingTags}
              >
                {refreshing ? (
                  <ActivityIndicator size="small" color={colors.primary} />
                ) : (
                  <>
                    <Ionicons
                      name="refresh-outline"
                      size={13}
                      color={colors.primary}
                    />
                    <Text
                      style={[styles.clearLinkText, { color: colors.primary }]}
                    >
                      Làm mới
                    </Text>
                  </>
                )}
              </TouchableOpacity>
            </View>

            {loadingTags && trendingTags.length === 0 ? (
              <View style={styles.tagLoaderRow}>
                <ActivityIndicator size="small" color={colors.primary} />
                <Text
                  style={[styles.tagLoaderText, { color: colors.textSecondary }]}
                >
                  Đang tải từ khóa nổi bật...
                </Text>
              </View>
            ) : trendingTags.length === 0 ? (
              <TouchableOpacity
                style={[
                  styles.emptyTagsBox,
                  {
                    backgroundColor: colors.card,
                    borderColor: colors.cardBorder,
                  },
                ]}
                onPress={() => fetchTrendingTags(true)}
                activeOpacity={0.75}
              >
                <Ionicons
                  name="cloud-offline-outline"
                  size={16}
                  color={colors.textSecondary}
                />
                <Text
                  style={[
                    styles.emptyTagsText,
                    { color: colors.textSecondary },
                  ]}
                >
                  Chưa thể tải từ khóa trực tuyến. Chạm để thử lại
                </Text>
              </TouchableOpacity>
            ) : (
              <View style={styles.chipWrap}>
                {trendingTags.map((item, idx) => (
                  <TouchableOpacity
                    key={`${item.slug}-${idx}`}
                    style={[
                      styles.trendingChip,
                      {
                        backgroundColor: colors.card,
                        borderColor: colors.cardBorder,
                      },
                    ]}
                    activeOpacity={0.75}
                    onPress={() => handleSearch(item.name)}
                    onLongPress={() => {
                      if (Platform.OS !== "web") {
                        Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
                      }
                      router.push({
                        pathname: "/tag",
                        params: { tag: item.name, tagSlug: item.slug },
                      });
                    }}
                  >
                    <Text
                      style={[
                        styles.trendingChipHash,
                        { color: colors.primary },
                      ]}
                    >
                      #
                    </Text>
                    <Text
                      style={[styles.trendingChipText, { color: colors.text }]}
                    >
                      {item.name}
                    </Text>
                  </TouchableOpacity>
                ))}
              </View>
            )}
          </View>

          {/* Quick Studio Codes */}
          <View style={styles.sectionBlock}>
            <View style={styles.sectionHeaderRow}>
              <View style={styles.sectionTitleGroup}>
                <Ionicons
                  name="film-outline"
                  size={15}
                  color={colors.primary}
                />
                <Text style={[styles.sectionHeading, { color: colors.text }]}>
                  Mã Hãng Phim Phổ Biến
                </Text>
              </View>
            </View>
            <View style={styles.chipWrap}>
              {POPULAR_CODES.map((item, idx) => (
                <TouchableOpacity
                  key={idx}
                  style={[
                    styles.tagChip,
                    {
                      backgroundColor: colors.card,
                      borderColor: colors.cardBorder,
                    },
                  ]}
                  activeOpacity={0.75}
                  onPress={() => handleSearch(item)}
                >
                  <Text style={[styles.tagChipCode, { color: colors.primary }]}>
                    {item}
                  </Text>
                </TouchableOpacity>
              ))}
            </View>
          </View>

          {/* Popular Categories / Themes */}
          <View style={styles.sectionBlock}>
            <View style={styles.sectionHeaderRow}>
              <View style={styles.sectionTitleGroup}>
                <Ionicons name="sparkles" size={15} color={colors.primary} />
                <Text style={[styles.sectionHeading, { color: colors.text }]}>
                  Chủ Đề & Thể Loại HOT
                </Text>
              </View>
            </View>
            <View style={styles.chipWrap}>
              {POPULAR_TOPICS.map((item, idx) => (
                <TouchableOpacity
                  key={idx}
                  style={[
                    styles.tagChip,
                    {
                      backgroundColor: colors.card,
                      borderColor: colors.cardBorder,
                    },
                  ]}
                  activeOpacity={0.75}
                  onPress={() => handleSearch(item)}
                >
                  <Text style={[styles.tagChipTopic, { color: colors.text }]}>
                    #{item}
                  </Text>
                </TouchableOpacity>
              ))}
            </View>
          </View>
        </ScrollView>
      ) : null}

      {/* Loading Screen */}
      {loading ? (
        <View style={styles.centerBox}>
          <ActivityIndicator size="large" color={colors.primary} />
          <Text style={[styles.loadingText, { color: colors.textSecondary }]}>
            Đang tìm kiếm...
          </Text>
        </View>
      ) : hasSearched && movies.length === 0 ? (
        /* Empty Results */
        <View style={styles.centerBox}>
          <View
            style={[
              styles.emptyGlowCircle,
              {
                backgroundColor: colors.primaryAlpha,
                borderColor: colors.primary,
              },
            ]}
          >
            {Platform.OS === "ios" ? (
              <SymbolView
                name="magnifyingglass"
                size={38}
                tintColor={colors.primary}
              />
            ) : (
              <Ionicons
                name="search-outline"
                size={38}
                color={colors.primary}
              />
            )}
          </View>
          <Text style={[styles.emptyTitle, { color: colors.text }]}>
            Không tìm thấy kết quả
          </Text>
          <Text style={[styles.emptySubtitle, { color: colors.textSecondary }]}>
            Không có video nào khớp với từ khóa &ldquo;{keyword}&rdquo;. Hãy thử
            tìm kiếm theo mã phim (VD: SSIS-088) hoặc tên diễn viên khác.
          </Text>

          <TouchableOpacity
            style={[
              styles.retryBtn,
              { backgroundColor: colors.card, borderColor: colors.cardBorder },
            ]}
            activeOpacity={0.8}
            onPress={handleResetSearch}
          >
            <Ionicons name="refresh" size={15} color={colors.primary} />
            <Text style={[styles.retryBtnText, { color: colors.primary }]}>
              Thử từ khóa khác
            </Text>
          </TouchableOpacity>
        </View>
      ) : hasSearched && movies.length > 0 ? (
        /* Search Results Grid */
        <FlatList
          data={movies}
          keyExtractor={(item, index) => `${item.url}-${index}`}
          numColumns={2}
          columnWrapperStyle={styles.columnWrapper}
          contentContainerStyle={styles.listContent}
          showsVerticalScrollIndicator={false}
          refreshControl={
            <RefreshControl
              refreshing={refreshing}
              onRefresh={() => handleSearch(keyword)}
              tintColor={colors.primary}
              colors={[colors.primary]}
            />
          }
          ListHeaderComponent={
            <View style={styles.resultsSummaryBar}>
              <Text
                style={[styles.summaryText, { color: colors.textSecondary }]}
              >
                Tìm thấy{" "}
                <Text style={{ color: colors.primary, fontWeight: "800" }}>
                  {movies.length}+
                </Text>{" "}
                phim cho &ldquo;{keyword}&rdquo;
              </Text>
            </View>
          }
          renderItem={({ item }) => <MovieCard movie={item} numColumns={2} />}
          onEndReached={handleLoadMore}
          onEndReachedThreshold={0.5}
          ListFooterComponent={
            loadingMore ? (
              <View style={styles.footerLoader}>
                <ActivityIndicator size="small" color={colors.primary} />
              </View>
            ) : null
          }
        />
      ) : null}
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  header: {
    flexDirection: "row",
    alignItems: "center",
    paddingHorizontal: 16,
    paddingTop: 10,
    paddingBottom: 12,
    gap: 10,
  },
  iconCircle: {
    width: 40,
    height: 40,
    borderRadius: 20,
    borderWidth: 1,
    justifyContent: "center",
    alignItems: "center",
  },
  searchBar: {
    flex: 1,
    flexDirection: "row",
    alignItems: "center",
    paddingHorizontal: 12,
    height: 42,
    borderRadius: 21,
    borderWidth: 1,
    gap: 8,
  },
  input: {
    flex: 1,
    fontSize: 14,
    paddingVertical: 0,
  },
  searchBtn: {
    paddingHorizontal: 16,
    paddingVertical: 10,
    borderRadius: 21,
    justifyContent: "center",
    alignItems: "center",
    shadowColor: "#000",
    shadowOpacity: 0.15,
    shadowRadius: 4,
    elevation: 2,
  },
  searchBtnText: {
    color: "#FFFFFF",
    fontSize: 13,
    fontWeight: "700",
  },
  hubContainer: {
    flex: 1,
  },
  hubContent: {
    paddingHorizontal: 16,
    paddingTop: 10,
    paddingBottom: 120,
    gap: 22,
  },
  sectionBlock: {
    gap: 10,
  },
  sectionHeaderRow: {
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "center",
  },
  sectionTitleGroup: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
  },
  sectionHeading: {
    fontSize: 14,
    fontWeight: "700",
    letterSpacing: -0.2,
  },
  clearLinkText: {
    fontSize: 12,
    fontWeight: "600",
  },
  refreshTagsBtn: {
    flexDirection: "row",
    alignItems: "center",
    gap: 4,
    paddingVertical: 2,
    paddingHorizontal: 4,
  },
  chipWrap: {
    flexDirection: "row",
    flexWrap: "wrap",
    gap: 8,
  },
  recentChip: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    paddingHorizontal: 12,
    paddingVertical: 8,
    borderRadius: 16,
    borderWidth: 1,
  },
  recentChipText: {
    fontSize: 12,
    fontWeight: "600",
  },
  tagChip: {
    paddingHorizontal: 12,
    paddingVertical: 8,
    borderRadius: 16,
    borderWidth: 1,
  },
  tagChipCode: {
    fontSize: 12,
    fontWeight: "800",
    letterSpacing: 0.4,
  },
  tagChipTopic: {
    fontSize: 12,
    fontWeight: "600",
  },
  trendingChip: {
    flexDirection: "row",
    alignItems: "center",
    gap: 4,
    paddingHorizontal: 12,
    paddingVertical: 8,
    borderRadius: 16,
    borderWidth: 1,
  },
  trendingChipHash: {
    fontSize: 12,
    fontWeight: "800",
  },
  trendingChipText: {
    fontSize: 12,
    fontWeight: "600",
  },
  hotBadge: {
    paddingHorizontal: 6,
    paddingVertical: 2,
    borderRadius: 6,
    marginLeft: 2,
  },
  hotBadgeText: {
    fontSize: 9.5,
    fontWeight: "800",
    letterSpacing: 0.5,
  },
  tagLoaderRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
    paddingVertical: 6,
  },
  tagLoaderText: {
    fontSize: 12,
    fontWeight: "500",
  },
  emptyTagsBox: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
    gap: 8,
    paddingVertical: 14,
    paddingHorizontal: 16,
    borderRadius: 12,
    borderWidth: 1,
  },
  emptyTagsText: {
    fontSize: 12,
    fontWeight: "500",
  },
  centerBox: {
    flex: 1,
    justifyContent: "center",
    alignItems: "center",
    paddingHorizontal: 32,
    gap: 12,
  },
  loadingText: {
    fontSize: 13,
    fontWeight: "600",
    marginTop: 8,
  },
  emptyGlowCircle: {
    width: 80,
    height: 80,
    borderRadius: 40,
    borderWidth: 1,
    justifyContent: "center",
    alignItems: "center",
    marginBottom: 6,
  },
  emptyTitle: {
    fontSize: 18,
    fontWeight: "800",
    textAlign: "center",
    letterSpacing: -0.3,
  },
  emptySubtitle: {
    fontSize: 13,
    textAlign: "center",
    lineHeight: 19,
  },
  retryBtn: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    paddingHorizontal: 16,
    paddingVertical: 10,
    borderRadius: 20,
    borderWidth: 1,
    marginTop: 8,
  },
  retryBtnText: {
    fontSize: 13,
    fontWeight: "700",
  },
  columnWrapper: {
    gap: 10,
    paddingHorizontal: 16,
    marginBottom: 12,
  },
  listContent: {
    paddingTop: 8,
    paddingBottom: 120,
  },
  resultsSummaryBar: {
    paddingHorizontal: 16,
    paddingBottom: 10,
  },
  summaryText: {
    fontSize: 12,
    fontWeight: "600",
  },
  footerLoader: {
    paddingVertical: 20,
    alignItems: "center",
  },
});
