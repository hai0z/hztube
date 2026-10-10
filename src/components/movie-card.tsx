import { useAppTheme } from "@/context/theme-context";
import { StorageService } from "@/services/storage";
import { Movie } from "@/services/types";
import { Ionicons } from "@expo/vector-icons";
import * as Haptics from "expo-haptics";
import { Image } from "expo-image";
import { LinearGradient } from "expo-linear-gradient";
import { Link, useRouter } from "expo-router";
import React, { useState } from "react";
import {
  ActionSheetIOS,
  Alert,
  Dimensions,
  Platform,
  Pressable,
  Share,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from "react-native";

interface MovieCardProps {
  movie: Movie;
  numColumns?: number;
  width?: number;
  rank?: number;
  style?: any;
}

const { width: SCREEN_WIDTH } = Dimensions.get("window");

export const MovieCard: React.FC<MovieCardProps> = ({
  movie,
  numColumns = 2,
  width: customWidth,
  rank,
  style,
}) => {
  const router = useRouter();
  const { colors, isDark } = useAppTheme();
  const [isFav, setIsFav] = useState(false);
  const [watchProgress, setWatchProgress] = useState<number | null>(null);

  React.useEffect(() => {
    StorageService.isFavorite(movie.url).then(setIsFav);
    StorageService.getWatchProgress(movie.url).then((prog) => {
      if (prog && (prog.progress > 0 || prog.currentTime >= 2)) {
        setWatchProgress(prog.progress > 0 ? prog.progress : 0.06);
      } else {
        setWatchProgress(null);
      }
    });
  }, [movie.url]);

  const handlePress = () => {
    if (Platform.OS !== "web") {
      Haptics.selectionAsync();
    }
    router.push({
      pathname: "/detail",
      params: {
        url: movie.url,
        title: movie.title,
        thumbnail: movie.thumbnail || "",
      },
    });
  };

  const handleToggleFavorite = async () => {
    if (Platform.OS !== "web") {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    }
    const nextState = await StorageService.toggleFavorite(movie);
    setIsFav(nextState);
  };

  const handleShare = async () => {
    try {
      await Share.share({
        title: movie.title,
        message: `${movie.title} - ${movie.url}`,
        url: movie.url,
      });
    } catch {
      // ignore
    }
  };

  const handleLongPress = () => {
    if (Platform.OS !== "web") {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    }

    if (Platform.OS === "ios") {
      ActionSheetIOS.showActionSheetWithOptions(
        {
          title: movie.title,
          options: [
            "Hủy",
            "Xem ngay",
            isFav ? "Bỏ lưu yêu thích" : "Lưu vào yêu thích",
            "Chia sẻ video",
          ],
          cancelButtonIndex: 0,
        },
        (buttonIndex) => {
          if (buttonIndex === 1) {
            handlePress();
          } else if (buttonIndex === 2) {
            handleToggleFavorite();
          } else if (buttonIndex === 3) {
            handleShare();
          }
        },
      );
    } else {
      Alert.alert(movie.title, "Tùy chọn video", [
        { text: "Hủy", style: "cancel" },
        { text: "Xem ngay", onPress: handlePress },
        {
          text: isFav ? "Bỏ lưu yêu thích" : "Lưu vào yêu thích",
          onPress: handleToggleFavorite,
        },
        { text: "Chia sẻ video", onPress: handleShare },
      ]);
    }
  };

  const cardWidth =
    customWidth ?? (SCREEN_WIDTH - 16 * 2 - (numColumns - 1) * 12) / numColumns;

  const cardStyle = StyleSheet.flatten([
    styles.card,
    {
      width: cardWidth,
      backgroundColor: colors.card,
      borderColor: colors.cardBorder,
      shadowColor: isDark ? "#000000" : "rgba(0, 0, 0, 0.12)",
      shadowOpacity: isDark ? 0.35 : 0.08,
    },
    style,
  ]);

  return (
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
        style={cardStyle}
        onLongPress={handleLongPress}
        delayLongPress={450}
      >
        {/* Poster & Badges Container */}
        <View style={styles.imageWrap}>
          <Link.AppleZoom>
            <Image
              source={
                movie.thumbnail
                  ? { uri: movie.thumbnail }
                  : require("@/assets/images/icon.png")
              }
              style={styles.image}
              contentFit="cover"
              transition={300}
            />
          </Link.AppleZoom>

          {/* Bottom Gradient Overlay for Badge Readability */}
          <LinearGradient
            colors={[
              "transparent",
              "rgba(0, 0, 0, 0.25)",
              "rgba(0, 0, 0, 0.8)",
            ]}
            locations={[0.3, 0.65, 1]}
            style={styles.imageOverlay}
          />

          {/* Top Row: Code Badge & Quick Favorite Button */}
          <View style={styles.topBadgeRow}>
            {movie.code ? (
              <View
                style={[
                  styles.codeBadge,
                  {
                    backgroundColor: isDark
                      ? "rgba(10, 12, 18, 0.85)"
                      : "rgba(255, 255, 255, 0.9)",
                    borderColor: colors.primaryAlpha,
                  },
                ]}
              >
                <Text style={[styles.codeText, { color: colors.primary }]}>
                  {movie.code}
                </Text>
              </View>
            ) : (
              <View />
            )}

            {/* Quick 1-Tap Favorite Glass Button */}
            <TouchableOpacity
              style={[
                styles.favButton,
                {
                  backgroundColor: isFav
                    ? colors.primaryAlpha
                    : isDark
                      ? "rgba(10, 12, 18, 0.75)"
                      : "rgba(255, 255, 255, 0.88)",
                  borderColor: isFav
                    ? colors.primary
                    : isDark
                      ? "rgba(255, 255, 255, 0.18)"
                      : "rgba(0, 0, 0, 0.12)",
                },
              ]}
              onPress={(e) => {
                e.stopPropagation?.();
                handleToggleFavorite();
              }}
              activeOpacity={0.7}
              hitSlop={{ top: 8, bottom: 8, left: 8, right: 8 }}
            >
              <Ionicons
                name={isFav ? "heart" : "heart-outline"}
                size={14}
                color={
                  isFav ? colors.primary : isDark ? "#FFFFFF" : colors.text
                }
              />
            </TouchableOpacity>
          </View>

          {/* Bottom Row on Poster: Ribbon / Views / Rank / Play Cue */}
          <View style={styles.bottomRow}>
            <View style={styles.bottomLeftGroup}>
              {movie.ribbon ? (
                <View
                  style={[
                    styles.ribbonBadge,
                    { backgroundColor: colors.primary },
                  ]}
                >
                  <Text style={styles.ribbonText} numberOfLines={1}>
                    {movie.ribbon}
                  </Text>
                </View>
              ) : null}

              {movie.view ? (
                <View style={styles.viewBadge}>
                  <Ionicons name="eye" size={10} color="#E0E2EC" />
                  <Text style={styles.viewText}>{movie.view}</Text>
                </View>
              ) : null}
            </View>

            {rank && (
              <View
                style={[styles.rankBadge, { backgroundColor: colors.primary }]}
              >
                <Text style={styles.rankText}>#{rank}</Text>
              </View>
            )}
          </View>

          {/* Watch Progress Bar */}
          {watchProgress !== null ? (
            <View style={styles.cardProgressTrack}>
              <View
                style={[
                  styles.cardProgressFill,
                  {
                    width: `${Math.min(100, Math.max(4, Math.round(watchProgress * 100)))}%`,
                    backgroundColor: colors.primary,
                  },
                ]}
              />
            </View>
          ) : null}
        </View>

        {/* Card Info Section */}
        <View style={styles.info}>
          <Text
            style={[styles.title, { color: colors.text }]}
            numberOfLines={2}
          >
            {movie.title}
          </Text>
        </View>
      </Pressable>
    </Link>
  );
};

const styles = StyleSheet.create({
  card: {
    marginBottom: 16,
    borderRadius: 16,
    borderWidth: 1,
    overflow: "hidden",
    shadowOffset: { width: 0, height: 6 },
    shadowRadius: 10,
    elevation: 3,
  },
  pressed: {
    opacity: 0.9,
    transform: [{ scale: 0.975 }],
  },
  imageWrap: {
    width: "100%",
    aspectRatio: 16 / 10,
    position: "relative",
    backgroundColor: "rgba(0, 0, 0, 0.08)",
  },
  image: {
    width: "100%",
    height: "100%",
  },
  imageOverlay: {
    ...StyleSheet.absoluteFill,
  },
  topBadgeRow: {
    position: "absolute",
    top: 8,
    left: 8,
    right: 8,
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "center",
    zIndex: 2,
  },
  codeBadge: {
    paddingHorizontal: 7,
    paddingVertical: 3,
    borderRadius: 6,
    borderWidth: 1,
  },
  codeText: {
    fontSize: 10,
    fontWeight: "800",
    letterSpacing: 0.5,
  },
  favButton: {
    width: 28,
    height: 28,
    borderRadius: 14,
    borderWidth: 1,
    justifyContent: "center",
    alignItems: "center",
    shadowColor: "#000",
    shadowOpacity: 0.2,
    shadowRadius: 4,
    elevation: 2,
  },
  bottomRow: {
    position: "absolute",
    bottom: 8,
    left: 8,
    right: 8,
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "center",
    zIndex: 2,
  },
  bottomLeftGroup: {
    flexDirection: "row",
    alignItems: "center",
    gap: 5,
    flex: 1,
    marginRight: 6,
  },
  ribbonBadge: {
    paddingHorizontal: 6,
    paddingVertical: 2.5,
    borderRadius: 5,
  },
  ribbonText: {
    color: "#FFFFFF",
    fontSize: 9,
    fontWeight: "800",
    letterSpacing: 0.4,
    textTransform: "uppercase",
  },
  viewBadge: {
    flexDirection: "row",
    alignItems: "center",
    gap: 3.5,
    backgroundColor: "rgba(10, 12, 18, 0.72)",
    paddingHorizontal: 6,
    paddingVertical: 2.5,
    borderRadius: 5,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.1)",
  },
  viewText: {
    color: "#E0E2EC",
    fontSize: 9.5,
    fontWeight: "600",
  },
  rankBadge: {
    paddingHorizontal: 7,
    paddingVertical: 2.5,
    borderRadius: 6,
    shadowColor: "#000",
    shadowOpacity: 0.2,
    shadowRadius: 3,
  },
  rankText: {
    color: "#FFFFFF",
    fontSize: 10,
    fontWeight: "900",
    fontStyle: "italic",
  },
  playCue: {
    width: 22,
    height: 22,
    borderRadius: 11,
    backgroundColor: "rgba(10, 12, 18, 0.75)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.15)",
    justifyContent: "center",
    alignItems: "center",
  },
  info: {
    paddingHorizontal: 10,
    paddingTop: 10,
    paddingBottom: 12,
    gap: 6,
  },
  title: {
    fontSize: 13,
    lineHeight: 18,
    fontWeight: "700",
    letterSpacing: -0.2,
  },
  footerRow: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    marginTop: 2,
  },
  footerAction: {
    flexDirection: "row",
    alignItems: "center",
    gap: 4,
  },
  footerActionText: {
    fontSize: 11,
    fontWeight: "600",
  },
  sitePill: {
    paddingHorizontal: 5,
    paddingVertical: 1.5,
    borderRadius: 4,
  },
  sitePillText: {
    fontSize: 8.5,
    fontWeight: "800",
    letterSpacing: 0.5,
  },
  cardProgressTrack: {
    position: "absolute",
    bottom: 0,
    left: 0,
    right: 0,
    height: 3,
    backgroundColor: "rgba(255, 255, 255, 0.28)",
  },
  cardProgressFill: {
    height: "100%",
  },
});
