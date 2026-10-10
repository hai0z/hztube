import { MovieCard } from "@/components/movie-card";
import { IncognitoButton } from "@/components/incognito-button";
import { useAppTheme } from "@/context/theme-context";
import { StorageService } from "@/services/storage";
import { Movie, WatchProgress } from "@/services/types";
import { Ionicons } from "@expo/vector-icons";
import * as Haptics from "expo-haptics";
import { useFocusEffect, useRouter } from "expo-router";
import { SymbolView } from "expo-symbols";
import React, { useCallback, useState } from "react";
import {
  Alert,
  FlatList,
  Platform,
  RefreshControl,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from "react-native";
import { SafeAreaView } from "react-native-safe-area-context";

type TabType = "continue" | "favorites" | "history";

export default function LibraryScreen() {
  const router = useRouter();
  const { colors } = useAppTheme();
  const [activeTab, setActiveTab] = useState<TabType>("continue");
  const [continueWatching, setContinueWatching] = useState<WatchProgress[]>([]);
  const [favorites, setFavorites] = useState<Movie[]>([]);
  const [history, setHistory] = useState<Movie[]>([]);
  const [refreshing, setRefreshing] = useState<boolean>(false);

  const loadData = useCallback(async () => {
    try {
      const [continueList, favs, hist] = await Promise.all([
        StorageService.getContinueWatching(),
        StorageService.getFavorites(),
        StorageService.getHistory(),
      ]);
      setContinueWatching(continueList);
      setFavorites(favs);
      setHistory(hist);
    } catch {
      // ignore
    }
  }, []);

  // Reload data every time Library tab comes into focus
  useFocusEffect(
    useCallback(() => {
      loadData();
    }, [loadData])
  );

  const onRefresh = async () => {
    setRefreshing(true);
    if (Platform.OS !== "web") Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
    await loadData();
    setRefreshing(false);
  };

  const handleClearHistory = () => {
    if (Platform.OS !== "web") {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Warning);
    }
    Alert.alert(
      "Xóa lịch sử xem",
      "Bạn có chắc chắn muốn xóa toàn bộ lịch sử xem không?",
      [
        { text: "Hủy", style: "cancel" },
        {
          text: "Xóa tất cả",
          style: "destructive",
          onPress: async () => {
            await StorageService.clearHistory();
            setHistory([]);
            if (Platform.OS !== "web") {
              Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
            }
          },
        },
      ]
    );
  };

  const handleClearContinueWatching = () => {
    if (Platform.OS !== "web") {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Warning);
    }
    Alert.alert(
      "Xóa tiến trình xem",
      "Bạn có chắc chắn muốn xóa toàn bộ danh sách đang xem dở không?",
      [
        { text: "Hủy", style: "cancel" },
        {
          text: "Xóa tất cả",
          style: "destructive",
          onPress: async () => {
            await StorageService.clearContinueWatching();
            setContinueWatching([]);
            if (Platform.OS !== "web") {
              Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
            }
          },
        },
      ]
    );
  };

  const handleTabChange = (tab: TabType) => {
    if (activeTab !== tab) {
      if (Platform.OS !== "web") Haptics.selectionAsync();
      setActiveTab(tab);
    }
  };

  const currentList =
    activeTab === "continue"
      ? continueWatching.map((item) => item.movie)
      : activeTab === "favorites"
      ? favorites
      : history;

  return (
    <SafeAreaView
      style={[styles.container, { backgroundColor: colors.background }]}
      edges={["top", "left", "right"]}
    >
      {/* Apple TV Header */}
      <View style={styles.header}>
        <View style={{ flexDirection: "row", justifyContent: "space-between", alignItems: "flex-start" }}>
          <View style={[styles.headerTitleGroup, { flex: 1, paddingRight: 10 }]}>
            <View
              style={[
                styles.badge,
                { backgroundColor: colors.primaryAlpha, borderColor: colors.primary },
              ]}
            >
              <Ionicons name="bookmark" size={12} color={colors.primary} />
              <Text style={[styles.badgeText, { color: colors.primary }]}>
                THƯ VIỆN CÁ NHÂN
              </Text>
            </View>
            <Text style={[styles.headerTitle, { color: colors.text }]}>
              Bộ Sưu Tập
            </Text>
            <Text style={[styles.headerSubtitle, { color: colors.textSecondary }]}>
              Quản lý danh sách video xem dở, yêu thích và lịch sử xem
            </Text>
          </View>

          <IncognitoButton size="small" />
        </View>
      </View>

      {/* Apple TV Segmented Switcher */}
      <View style={styles.tabSwitcherWrapper}>
        <View
          style={[
            styles.segmentedContainer,
            { backgroundColor: colors.card, borderColor: colors.cardBorder },
          ]}
        >
          {/* Tab 1: Đang xem */}
          <TouchableOpacity
            style={[
              styles.segmentBtn,
              activeTab === "continue" && [
                styles.segmentBtnActive,
                { backgroundColor: colors.primary },
              ],
            ]}
            activeOpacity={0.8}
            onPress={() => handleTabChange("continue")}
          >
            <Ionicons
              name={activeTab === "continue" ? "play-circle" : "play-circle-outline"}
              size={15}
              color={activeTab === "continue" ? "#FFFFFF" : colors.textSecondary}
            />
            <Text
              style={[
                styles.segmentText,
                { color: activeTab === "continue" ? "#FFFFFF" : colors.textSecondary },
                activeTab === "continue" && styles.segmentTextActive,
              ]}
              numberOfLines={1}
            >
              Đang xem
            </Text>
            <View
              style={[
                styles.countBadge,
                {
                  backgroundColor:
                    activeTab === "continue"
                      ? "rgba(255, 255, 255, 0.25)"
                      : colors.primaryAlpha,
                },
              ]}
            >
              <Text
                style={[
                  styles.countText,
                  { color: activeTab === "continue" ? "#FFFFFF" : colors.primary },
                ]}
              >
                {continueWatching.length}
              </Text>
            </View>
          </TouchableOpacity>

          {/* Tab 2: Yêu thích */}
          <TouchableOpacity
            style={[
              styles.segmentBtn,
              activeTab === "favorites" && [
                styles.segmentBtnActive,
                { backgroundColor: colors.primary },
              ],
            ]}
            activeOpacity={0.8}
            onPress={() => handleTabChange("favorites")}
          >
            <Ionicons
              name={activeTab === "favorites" ? "heart" : "heart-outline"}
              size={15}
              color={activeTab === "favorites" ? "#FFFFFF" : colors.textSecondary}
            />
            <Text
              style={[
                styles.segmentText,
                { color: activeTab === "favorites" ? "#FFFFFF" : colors.textSecondary },
                activeTab === "favorites" && styles.segmentTextActive,
              ]}
              numberOfLines={1}
            >
              Yêu thích
            </Text>
            <View
              style={[
                styles.countBadge,
                {
                  backgroundColor:
                    activeTab === "favorites"
                      ? "rgba(255, 255, 255, 0.25)"
                      : colors.primaryAlpha,
                },
              ]}
            >
              <Text
                style={[
                  styles.countText,
                  { color: activeTab === "favorites" ? "#FFFFFF" : colors.primary },
                ]}
              >
                {favorites.length}
              </Text>
            </View>
          </TouchableOpacity>

          {/* Tab 3: Đã xem */}
          <TouchableOpacity
            style={[
              styles.segmentBtn,
              activeTab === "history" && [
                styles.segmentBtnActive,
                { backgroundColor: colors.primary },
              ],
            ]}
            activeOpacity={0.8}
            onPress={() => handleTabChange("history")}
          >
            <Ionicons
              name={activeTab === "history" ? "time" : "time-outline"}
              size={15}
              color={activeTab === "history" ? "#FFFFFF" : colors.textSecondary}
            />
            <Text
              style={[
                styles.segmentText,
                { color: activeTab === "history" ? "#FFFFFF" : colors.textSecondary },
                activeTab === "history" && styles.segmentTextActive,
              ]}
              numberOfLines={1}
            >
              Đã xem
            </Text>
            <View
              style={[
                styles.countBadge,
                {
                  backgroundColor:
                    activeTab === "history"
                      ? "rgba(255, 255, 255, 0.25)"
                      : colors.primaryAlpha,
                },
              ]}
            >
              <Text
                style={[
                  styles.countText,
                  { color: activeTab === "history" ? "#FFFFFF" : colors.primary },
                ]}
              >
                {history.length}
              </Text>
            </View>
          </TouchableOpacity>
        </View>
      </View>

      {/* Sub-bar: Status and Clear action */}
      {currentList.length > 0 ? (
        <View style={styles.statusBar}>
          <Text style={[styles.statusText, { color: colors.textSecondary }]}>
            {activeTab === "continue"
              ? `Đang có ${continueWatching.length} video xem dở`
              : activeTab === "favorites"
              ? `Đang lưu ${favorites.length} video`
              : `Đã xem ${history.length} video gần đây`}
          </Text>

          {activeTab === "continue" ? (
            <TouchableOpacity
              style={[
                styles.clearActionBtn,
                { backgroundColor: colors.card, borderColor: colors.cardBorder },
              ]}
              onPress={handleClearContinueWatching}
              activeOpacity={0.7}
            >
              <Ionicons name="trash-outline" size={13} color={colors.primary} />
              <Text style={[styles.clearActionText, { color: colors.primary }]}>
                Xóa danh sách
              </Text>
            </TouchableOpacity>
          ) : activeTab === "history" ? (
            <TouchableOpacity
              style={[
                styles.clearActionBtn,
                { backgroundColor: colors.card, borderColor: colors.cardBorder },
              ]}
              onPress={handleClearHistory}
              activeOpacity={0.7}
            >
              <Ionicons name="trash-outline" size={13} color={colors.primary} />
              <Text style={[styles.clearActionText, { color: colors.primary }]}>
                Xóa lịch sử
              </Text>
            </TouchableOpacity>
          ) : null}
        </View>
      ) : null}

      {/* Main Content Area */}
      {currentList.length === 0 ? (
        <View style={styles.emptyContainer}>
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
                name={
                  activeTab === "continue"
                    ? "play.circle"
                    : activeTab === "favorites"
                    ? "heart.slash"
                    : "clock"
                }
                size={40}
                tintColor={colors.primary}
              />
            ) : (
              <Ionicons
                name={
                  activeTab === "continue"
                    ? "play-circle-outline"
                    : activeTab === "favorites"
                    ? "heart-dislike-outline"
                    : "time-outline"
                }
                size={40}
                color={colors.primary}
              />
            )}
          </View>
          <Text style={[styles.emptyTitle, { color: colors.text }]}>
            {activeTab === "continue"
              ? "Chưa có phim đang xem dở"
              : activeTab === "favorites"
              ? "Chưa có phim yêu thích"
              : "Chưa có lịch sử phát"}
          </Text>
          <Text style={[styles.emptySubtitle, { color: colors.textSecondary }]}>
            {activeTab === "continue"
              ? "Khi bạn xem bất kỳ video nào, tiến trình phát sẽ được tự động ghi nhớ tại đây để bạn có thể xem tiếp bất cứ lúc nào."
              : activeTab === "favorites"
              ? "Nhấn nút 'Yêu thích' khi xem bất kỳ video nào để thêm vào bộ sưu tập cá nhân của bạn."
              : "Các bộ phim bạn đã xem sẽ được tự động lưu lại tại đây để tiếp tục theo dõi thuận tiện."}
          </Text>

          <TouchableOpacity
            style={[styles.emptyCtaBtn, { backgroundColor: colors.primary }]}
            activeOpacity={0.85}
            onPress={() => router.push("/explore")}
          >
            <Ionicons name="compass-outline" size={17} color="#FFFFFF" />
            <Text style={styles.emptyCtaBtnText}>Khám phá phim ngay</Text>
          </TouchableOpacity>
        </View>
      ) : (
        <FlatList
          data={currentList}
          keyExtractor={(item, index) => `${activeTab}-${item.url}-${index}`}
          numColumns={2}
          columnWrapperStyle={styles.columnWrapper}
          contentContainerStyle={styles.listContent}
          renderItem={({ item, index }) => (
            <MovieCard
              key={`${activeTab}-${item.url}-${index}`}
              movie={item}
              numColumns={2}
            />
          )}
          showsVerticalScrollIndicator={false}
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
  header: {
    paddingHorizontal: 16,
    paddingTop: 10,
    paddingBottom: 8,
  },
  headerTitleGroup: {
    gap: 4,
  },
  badge: {
    flexDirection: "row",
    alignItems: "center",
    alignSelf: "flex-start",
    paddingHorizontal: 8,
    paddingVertical: 3,
    borderRadius: 6,
    borderWidth: 1,
    gap: 5,
    marginBottom: 4,
  },
  badgeText: {
    fontSize: 10,
    fontWeight: "800",
    letterSpacing: 0.6,
  },
  headerTitle: {
    fontSize: 26,
    fontWeight: "900",
    letterSpacing: -0.5,
  },
  headerSubtitle: {
    fontSize: 13,
    lineHeight: 18,
    fontWeight: "500",
  },
  tabSwitcherWrapper: {
    paddingHorizontal: 16,
    marginTop: 8,
    marginBottom: 10,
  },
  segmentedContainer: {
    flexDirection: "row",
    alignItems: "center",
    padding: 4,
    borderRadius: 22,
    borderWidth: 1,
  },
  segmentBtn: {
    flex: 1,
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
    gap: 4,
    paddingVertical: 8,
    paddingHorizontal: 4,
    borderRadius: 18,
  },
  segmentBtnActive: {
    shadowColor: "#000",
    shadowOpacity: 0.15,
    shadowRadius: 4,
    elevation: 2,
  },
  segmentText: {
    fontSize: 12,
    fontWeight: "600",
  },
  segmentTextActive: {
    fontWeight: "800",
  },
  countBadge: {
    paddingHorizontal: 5,
    paddingVertical: 1.5,
    borderRadius: 8,
  },
  countText: {
    fontSize: 10,
    fontWeight: "800",
  },
  statusBar: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    paddingHorizontal: 16,
    marginBottom: 10,
  },
  statusText: {
    fontSize: 12,
    fontWeight: "600",
  },
  clearActionBtn: {
    flexDirection: "row",
    alignItems: "center",
    gap: 4,
    paddingHorizontal: 10,
    paddingVertical: 5,
    borderRadius: 12,
    borderWidth: 1,
  },
  clearActionText: {
    fontSize: 12,
    fontWeight: "700",
  },
  emptyContainer: {
    flex: 1,
    justifyContent: "center",
    alignItems: "center",
    paddingHorizontal: 36,
    gap: 12,
    paddingBottom: 40,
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
    lineHeight: 20,
    textAlign: "center",
    maxWidth: 290,
  },
  emptyCtaBtn: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
    gap: 6,
    paddingHorizontal: 22,
    paddingVertical: 12,
    borderRadius: 22,
    marginTop: 8,
    shadowColor: "#000",
    shadowOpacity: 0.2,
    shadowRadius: 6,
    elevation: 3,
  },
  emptyCtaBtnText: {
    color: "#FFFFFF",
    fontSize: 14,
    fontWeight: "800",
  },
  listContent: {
    padding: 16,
    paddingBottom: 110,
  },
  columnWrapper: {
    justifyContent: "space-between",
  },
});
