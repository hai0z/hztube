/* eslint-disable react-hooks/immutability */
import { MovieCard } from "@/components/movie-card";
import { IncognitoButton } from "@/components/incognito-button";
import { NetflixPlayer } from "@/components/netflix-player";
import { useAppTheme } from "@/context/theme-context";
import { javhdz } from "@/services/javhdz";
import { StorageService } from "@/services/storage";
import { MovieDetail, Variant } from "@/services/types";
import { Host, Picker, Text as SwiftUIText } from "@expo/ui/swift-ui";
import { pickerStyle, tag, tint } from "@expo/ui/swift-ui/modifiers";
import { Ionicons } from "@expo/vector-icons";
import * as Haptics from "expo-haptics";
import * as ScreenOrientation from "expo-screen-orientation";
import { StatusBar } from "expo-status-bar";
import { useLocalSearchParams, useRouter } from "expo-router";
import { useVideoPlayer } from "expo-video";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  ActivityIndicator,
  BackHandler,
  Platform,
  ScrollView,
  Share,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from "react-native";
import { SafeAreaView } from "react-native-safe-area-context";

export default function DetailScreen() {
  const router = useRouter();
  const { colors, isDark } = useAppTheme();
  const params = useLocalSearchParams<{
    url: string;
    title?: string;
    thumbnail?: string;
  }>();

  const [movieDetail, setMovieDetail] = useState<MovieDetail | null>(null);
  const [loading, setLoading] = useState<boolean>(true);
  const [isFavorite, setIsFavorite] = useState<boolean>(false);
  const [activeStreamUrl, setActiveStreamUrl] = useState<string | null>(null);
  const [savedResumeTime, setSavedResumeTime] = useState<number | null>(null);
  const [showResumeBanner, setShowResumeBanner] = useState<boolean>(false);
  const [isFullscreen, setIsFullscreen] = useState<boolean>(false);
  const [baseDomain, setBaseDomain] = useState<string>(() =>
    javhdz.getBaseUrl().replace(/\/+$/, ""),
  );

  const handleToggleFullscreen = useCallback(async () => {
    const next = !isFullscreen;
    setIsFullscreen(next);
    if (Platform.OS !== "web") {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light).catch(() => {});
      try {
        if (next) {
          await ScreenOrientation.lockAsync(
            ScreenOrientation.OrientationLock.LANDSCAPE
          );
        } else {
          await ScreenOrientation.lockAsync(
            ScreenOrientation.OrientationLock.PORTRAIT_UP
          );
        }
      } catch (err) {
        console.warn("ScreenOrientation error:", err);
      }
    }
  }, [isFullscreen]);

  useEffect(() => {
    return () => {
      if (Platform.OS !== "web") {
        ScreenOrientation.lockAsync(
          ScreenOrientation.OrientationLock.PORTRAIT_UP
        ).catch(() => {});
      }
    };
  }, []);

  useEffect(() => {
    if (!isFullscreen) return;
    const backSub = BackHandler.addEventListener("hardwareBackPress", () => {
      handleToggleFullscreen();
      return true;
    });
    return () => {
      backSub.remove();
    };
  }, [isFullscreen, handleToggleFullscreen]);

  useEffect(() => {
    StorageService.getCustomDomain().then((domain) => {
      if (domain) {
        setBaseDomain(domain.replace(/\/+$/, ""));
      } else {
        setBaseDomain(javhdz.getBaseUrl().replace(/\/+$/, ""));
      }
    });
  }, []);

  const lastProgressRef = useRef<{
    currentTime: number;
    duration: number;
  } | null>(null);
  const movieDetailRef = useRef<MovieDetail | null>(null);

  useEffect(() => {
    movieDetailRef.current = movieDetail;
  }, [movieDetail]);

  const videoSource = useMemo(() => {
    if (!activeStreamUrl) return null;
    const origin = baseDomain || javhdz.getBaseUrl().replace(/\/+$/, "");
    return {
      uri: activeStreamUrl,
      headers: {
        Referer: `${origin}/`,
        Origin: origin,
        "User-Agent":
          "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36",
      },
    };
  }, [activeStreamUrl, baseDomain]);

  const player = useVideoPlayer(videoSource, (p) => {
    p.loop = false;
    p.muted = true;
    p.timeUpdateEventInterval = 1; // Emit timeUpdate every 1 second
    p.play();
  });

  useEffect(() => {
    if (!player) return;
    try {
      player.timeUpdateEventInterval = 1;
    } catch {
      // ignore
    }
  }, [player]);

  useEffect(() => {
    let isMounted = true;
    async function loadData() {
      if (!params.url) return;
      try {
        setLoading(true);
        const detail = await javhdz.getMovieDetail(params.url, "best");
        if (!isMounted) return;
        setMovieDetail(detail);

        const fav = await StorageService.isFavorite(detail.url);
        setIsFavorite(fav);

        await StorageService.addToHistory({
          site: detail.site,
          title: detail.title,
          url: detail.url,
          thumbnail: detail.thumbnail,
          code: detail.code,
        });

        // Load Continue Watching progress (check both detail.url and params.url)
        const prog =
          (await StorageService.getWatchProgress(detail.url)) ||
          (params.url
            ? await StorageService.getWatchProgress(params.url)
            : null);
        if (
          prog &&
          prog.currentTime >= 3 &&
          (!prog.duration || prog.currentTime < prog.duration * 0.95)
        ) {
          setSavedResumeTime(prog.currentTime);
          setShowResumeBanner(true);
        }

        const streamUrl = detail.video.playlist || detail.video.master;
        if (streamUrl) {
          setActiveStreamUrl(streamUrl);
        }
      } catch (err) {
        console.error("Error fetching detail:", err);
      } finally {
        if (isMounted) setLoading(false);
      }
    }

    loadData();

    return () => {
      isMounted = false;
    };
  }, [params.url]);

  // Track playback time, pause, and auto-resume
  useEffect(() => {
    if (!player || !movieDetail) return;

    let hasResumed = false;
    let lastSavedTime = 0;

    const timeUpdateSub = player.addListener("timeUpdate", (payload) => {
      const current = payload.currentTime;
      let total = 0;
      try {
        total = player.duration;
      } catch {
        // Native player might be releasing/transient
      }

      if (current > 0) {
        lastProgressRef.current = {
          currentTime: current,
          duration:
            total > 0 ? total : (lastProgressRef.current?.duration ?? 0),
        };
      }

      // Auto seek to saved resume point once when playback begins
      if (!hasResumed && savedResumeTime && savedResumeTime >= 3) {
        hasResumed = true;
        try {
          player.currentTime = savedResumeTime;
        } catch {
          // ignore
        }
      }

      // Throttle save progress to once every 3 seconds
      if (Math.abs(current - lastSavedTime) >= 3 && current >= 2) {
        lastSavedTime = current;
        StorageService.saveWatchProgress({
          movie: {
            site: movieDetail.site,
            title: movieDetail.title,
            url: movieDetail.url,
            thumbnail: movieDetail.thumbnail,
            code: movieDetail.code,
          },
          currentTime: current,
          duration:
            total > 0 ? total : (lastProgressRef.current?.duration ?? 0),
        }).catch(() => {});
      }
    });

    const playingSub = player.addListener("playingChange", (payload) => {
      if (!payload.isPlaying) {
        // Paused: immediately persist watch progress
        const last = lastProgressRef.current;
        if (last && last.currentTime >= 2) {
          StorageService.saveWatchProgress({
            movie: {
              site: movieDetail.site,
              title: movieDetail.title,
              url: movieDetail.url,
              thumbnail: movieDetail.thumbnail,
              code: movieDetail.code,
            },
            currentTime: last.currentTime,
            duration: last.duration,
          }).catch(() => {});
        }
      }
    });

    return () => {
      try {
        timeUpdateSub?.remove();
        playingSub?.remove();
      } catch {
        // ignore
      }

      // Safely save progress on unmount using stored ref values (NEVER call native getters in cleanup)
      const last = lastProgressRef.current;
      const detail = movieDetailRef.current ?? movieDetail;
      if (last && last.currentTime >= 2 && detail) {
        StorageService.saveWatchProgress({
          movie: {
            site: detail.site,
            title: detail.title,
            url: detail.url,
            thumbnail: detail.thumbnail,
            code: detail.code,
          },
          currentTime: last.currentTime,
          duration: last.duration > 0 ? last.duration : 0,
        }).catch(() => {});
      }
    };
  }, [player, movieDetail, savedResumeTime]);

  // Periodic backup interval to ensure progress is tracked even on streaming hiccups
  useEffect(() => {
    if (!player || !movieDetail) return;

    const interval = setInterval(() => {
      try {
        if (!player.playing) return;
        const current = player.currentTime;
        let total = 0;
        try {
          total = player.duration;
        } catch {
          // ignore
        }

        if (current >= 2) {
          lastProgressRef.current = {
            currentTime: current,
            duration:
              total > 0 ? total : (lastProgressRef.current?.duration ?? 0),
          };

          StorageService.saveWatchProgress({
            movie: {
              site: movieDetail.site,
              title: movieDetail.title,
              url: movieDetail.url,
              thumbnail: movieDetail.thumbnail,
              code: movieDetail.code,
            },
            currentTime: current,
            duration: total > 0 ? total : 0,
          }).catch(() => {});
        }
      } catch {
        // ignore
      }
    }, 4000);

    return () => clearInterval(interval);
  }, [player, movieDetail]);

  // Auto-hide resume banner after 5 seconds
  useEffect(() => {
    if (showResumeBanner) {
      const timer = setTimeout(() => {
        setShowResumeBanner(false);
      }, 5000);
      return () => clearTimeout(timer);
    }
  }, [showResumeBanner]);

  const handleSelectVariant = (variant: Variant) => {
    if (Platform.OS !== "web") Haptics.selectionAsync();
    setActiveStreamUrl(variant.url);
    if (player) {
      try {
        const origin = baseDomain || javhdz.getBaseUrl().replace(/\/+$/, "");
        const source = {
          uri: variant.url,
          headers: {
            Referer: `${origin}/`,
            Origin: origin,
            "User-Agent":
              "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36",
          },
        };
        if (typeof player.replaceAsync === "function") {
          player
            .replaceAsync(source)
            .then(() => {
              player.play();
            })
            .catch(() => {
              try {
                player.replace(source);
                player.play();
              } catch {
                // ignore
              }
            });
        } else {
          player.replace(source);
          player.play();
        }
      } catch {
        // ignore
      }
    }
  };

  const handleToggleFavorite = async () => {
    if (!movieDetail) return;
    if (Platform.OS !== "web") {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    }
    const nextState = await StorageService.toggleFavorite({
      site: movieDetail.site,
      title: movieDetail.title,
      url: movieDetail.url,
      thumbnail: movieDetail.thumbnail,
      code: movieDetail.code,
    });
    setIsFavorite(nextState);
  };

  const handleShare = async () => {
    if (!movieDetail) return;
    try {
      await Share.share({
        title: movieDetail.title,
        message: `${movieDetail.title} - Xem tại: ${movieDetail.url}`,
        url: movieDetail.url,
      });
    } catch {
      // ignore
    }
  };

  const handleTagPress = (tag: { name: string; url: string | null }) => {
    if (Platform.OS !== "web") Haptics.selectionAsync();
    router.push({
      pathname: "/tag",
      params: { tag: tag.name, tagSlug: tag.name },
    });
  };

  // Find active variant
  const activeVariant = useMemo(() => {
    if (!movieDetail?.video.variants?.length) return null;
    return (
      movieDetail.video.variants.find((v) => v.url === activeStreamUrl) ||
      movieDetail.video.variants[0]
    );
  }, [movieDetail, activeStreamUrl]);

  const formatOptionLabel = (res?: string | null, index?: number): string => {
    if (!res) return `Kênh ${index !== undefined ? index + 1 : ""}`;
    if (res.includes("3840x2160") || /4k/i.test(res)) return "4K (Ultra HD)";
    if (res.includes("1920x1080") || res.includes("1080"))
      return "1080p (Full HD)";
    if (res.includes("1280x720") || res.includes("720")) return "720p (HD)";
    if (res.includes("854x480") || res.includes("480")) return "480p (SD)";
    return res;
  };

  const qualityInfo = useMemo(() => {
    const res = activeVariant?.resolution || "";
    const is4k =
      res.includes("3840x2160") ||
      res.includes("2160") ||
      /4k/i.test(movieDetail?.title || "");
    const is1080 =
      res.includes("1920x1080") ||
      res.includes("1080") ||
      /1080/i.test(movieDetail?.title || "");
    const is720 =
      res.includes("1280x720") ||
      res.includes("720") ||
      /720/i.test(movieDetail?.title || "");

    let tagLabel = "HD";
    if (is4k) tagLabel = "4K";
    else if (is1080) tagLabel = "1080P";
    else if (is720) tagLabel = "720P";
    else if (res.includes("480")) tagLabel = "480P";

    return {
      tagLabel,
      is4k,
      hasHdr: is4k,
    };
  }, [activeVariant, movieDetail?.title]);

  const isVietsub = useMemo(() => {
    const title = movieDetail?.title?.toLowerCase() || "";
    return title.includes("vietsub") || title.includes("thuyết minh");
  }, [movieDetail?.title]);

  return (
    <SafeAreaView
      style={[styles.container, { backgroundColor: colors.background }]}
      edges={isFullscreen ? [] : ["top", "left", "right"]}
    >
      <StatusBar hidden={isFullscreen} style={isDark ? "light" : "dark"} />

      {/* Floating Glass Nav Bar */}
      {!isFullscreen && (
        <View style={styles.navBar}>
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

          <View style={styles.navBrandRow}>
            <Text style={[styles.brandTitleSmall, { color: colors.text }]}>
              hz<Text style={{ color: colors.primary }}>tv</Text>
              <Text style={{ color: colors.primary }}>+</Text>
            </Text>
          </View>

          <IncognitoButton size="small" showLabel={false} />
        </View>
      )}

      {/* Cinematic Player */}
      <View
        style={
          isFullscreen
            ? styles.fullscreenPlayerContainer
            : styles.playerContainer
        }
      >
        {activeStreamUrl ? (
          <NetflixPlayer
            player={player}
            title={movieDetail?.title}
            code={movieDetail?.code}
            activeVariant={activeVariant}
            variants={movieDetail?.video.variants || []}
            onSelectVariant={handleSelectVariant}
            onBack={() => router.back()}
            showResumeBanner={showResumeBanner}
            savedResumeTime={savedResumeTime}
            onRestartFromBeginning={() => {
              if (Platform.OS !== "web") Haptics.selectionAsync();
              if (player) {
                try {
                  player.currentTime = 0;
                  player.play();
                } catch {
                  // ignore
                }
              }
              if (lastProgressRef.current) {
                lastProgressRef.current.currentTime = 0;
              }
              setShowResumeBanner(false);
            }}
            onDismissResumeBanner={() => setShowResumeBanner(false)}
            isFullscreen={isFullscreen}
            onToggleFullscreen={handleToggleFullscreen}
          />
        ) : loading ? (
          <View style={styles.playerLoading}>
            <ActivityIndicator size="large" color={colors.primary} />
            <Text
              style={[
                styles.loadingStreamText,
                { color: colors.textSecondary },
              ]}
            >
              Đang kết nối luồng chiếu Apple TV...
            </Text>
          </View>
        ) : (
          <View style={styles.playerError}>
            <Ionicons
              name="alert-circle-outline"
              size={44}
              color={colors.primary}
            />
            <Text
              style={[styles.errorStreamText, { color: colors.textSecondary }]}
            >
              Không thể giải mã luồng video
            </Text>
          </View>
        )}
      </View>

      {/* Body Details */}
      {!isFullscreen && (
        <ScrollView
          contentContainerStyle={styles.scrollContent}
          showsVerticalScrollIndicator={false}
        >
        {loading && !movieDetail ? (
          <View style={styles.detailLoader}>
            <ActivityIndicator size="small" color={colors.primary} />
            <Text style={[styles.loadingText, { color: colors.textSecondary }]}>
              Đang tải thông tin phim...
            </Text>
          </View>
        ) : movieDetail ? (
          <View style={styles.body}>
            {/* Apple TV Badges & Title */}
            <View style={styles.titleSection}>
              <View style={styles.badgeRow}>
                <View
                  style={[
                    styles.appleTvBadge,
                    {
                      backgroundColor: colors.primaryAlpha,
                      borderColor: colors.primary,
                    },
                  ]}
                >
                  <Text
                    style={[styles.appleTvBadgeText, { color: colors.primary }]}
                  >
                    ORIGINAL
                  </Text>
                </View>

                {movieDetail.code ? (
                  <View
                    style={[
                      styles.codeBadge,
                      {
                        backgroundColor: isDark
                          ? "rgba(0, 229, 255, 0.12)"
                          : "rgba(0, 122, 255, 0.1)",
                        borderColor: isDark ? "#00E5FF" : colors.primary,
                      },
                    ]}
                  >
                    <Text
                      style={[
                        styles.codeBadgeText,
                        { color: isDark ? "#00E5FF" : colors.primary },
                      ]}
                    >
                      {movieDetail.code}
                    </Text>
                  </View>
                ) : null}

                {/* Resolution Badge */}
                <View
                  style={[
                    styles.metaBadge,
                    {
                      backgroundColor: isDark
                        ? "rgba(255, 255, 255, 0.1)"
                        : "rgba(0, 0, 0, 0.06)",
                      borderColor: isDark
                        ? "rgba(255, 255, 255, 0.18)"
                        : "rgba(0, 0, 0, 0.12)",
                    },
                  ]}
                >
                  <Text
                    style={[
                      styles.metaBadgeText,
                      {
                        color: colors.text,
                      },
                    ]}
                  >
                    {qualityInfo.tagLabel}
                  </Text>
                </View>

                {/* HDR Badge - only if 4K */}
                {qualityInfo.hasHdr ? (
                  <View
                    style={[
                      styles.metaBadge,
                      {
                        backgroundColor: isDark
                          ? "rgba(255, 255, 255, 0.1)"
                          : "rgba(0, 0, 0, 0.06)",
                        borderColor: isDark
                          ? "rgba(255, 255, 255, 0.18)"
                          : "rgba(0, 0, 0, 0.12)",
                      },
                    ]}
                  >
                    <Text
                      style={[
                        styles.metaBadgeText,
                        {
                          color: colors.text,
                        },
                      ]}
                    >
                      HDR
                    </Text>
                  </View>
                ) : null}

                {/* Vietsub / CC Badge */}
                {isVietsub ? (
                  <View
                    style={[
                      styles.metaBadge,
                      {
                        backgroundColor: isDark
                          ? "rgba(255, 255, 255, 0.1)"
                          : "rgba(0, 0, 0, 0.06)",
                        borderColor: isDark
                          ? "rgba(255, 255, 255, 0.18)"
                          : "rgba(0, 0, 0, 0.12)",
                      },
                    ]}
                  >
                    <Text
                      style={[
                        styles.metaBadgeText,
                        {
                          color: colors.text,
                        },
                      ]}
                    >
                      VIETSUB
                    </Text>
                  </View>
                ) : null}

                {/* 18+ Rating Badge */}
                <View
                  style={[
                    styles.metaBadge,
                    {
                      backgroundColor: isDark
                        ? "rgba(255, 255, 255, 0.1)"
                        : "rgba(0, 0, 0, 0.06)",
                      borderColor: isDark
                        ? "rgba(255, 255, 255, 0.18)"
                        : "rgba(0, 0, 0, 0.12)",
                    },
                  ]}
                >
                  <Text
                    style={[
                      styles.metaBadgeText,
                      {
                        color: colors.text,
                      },
                    ]}
                  >
                    18+
                  </Text>
                </View>

                {movieDetail.views ? (
                  <View
                    style={[
                      styles.viewBadge,
                      {
                        backgroundColor: isDark
                          ? "rgba(255, 255, 255, 0.08)"
                          : "rgba(0, 0, 0, 0.05)",
                      },
                    ]}
                  >
                    <Ionicons
                      name="eye-outline"
                      size={12}
                      color={colors.textSecondary}
                    />
                    <Text
                      style={[styles.viewText, { color: colors.textSecondary }]}
                    >
                      {movieDetail.views}
                    </Text>
                  </View>
                ) : null}
              </View>

              <Text style={[styles.movieTitle, { color: colors.text }]}>
                {movieDetail.title}
              </Text>
            </View>

            {/* Apple TV Action Buttons Row (Play button removed) */}
            <View style={styles.appleActionRow}>
              <TouchableOpacity
                activeOpacity={0.8}
                style={[
                  styles.appleActionBtn,
                  {
                    backgroundColor: colors.card,
                    borderColor: colors.cardBorder,
                  },
                  isFavorite && {
                    borderColor: colors.primary,
                    backgroundColor: colors.primaryAlpha,
                  },
                ]}
                onPress={handleToggleFavorite}
              >
                <Ionicons
                  name={isFavorite ? "heart" : "heart-outline"}
                  size={18}
                  color={isFavorite ? colors.primary : colors.text}
                />
                <Text
                  style={[
                    styles.appleActionBtnText,
                    { color: colors.text },
                    isFavorite && { color: colors.primary },
                  ]}
                >
                  {isFavorite ? "Đã lưu" : "Yêu thích"}
                </Text>
              </TouchableOpacity>

              <TouchableOpacity
                activeOpacity={0.8}
                style={[
                  styles.appleActionBtn,
                  {
                    backgroundColor: colors.card,
                    borderColor: colors.cardBorder,
                  },
                ]}
                onPress={handleShare}
              >
                <Ionicons name="share-outline" size={18} color={colors.text} />
                <Text
                  style={[styles.appleActionBtnText, { color: colors.text }]}
                >
                  Chia sẻ
                </Text>
              </TouchableOpacity>
            </View>

            {/* Quality Switcher using SwiftUI Menu Picker */}
            {movieDetail.video.variants.length > 0 ? (
              <View
                style={[
                  styles.qualitySectionCard,
                  {
                    backgroundColor: colors.card,
                    borderColor: colors.cardBorder,
                  },
                ]}
              >
                <View style={styles.qualityLabelRow}>
                  <Ionicons
                    name="sparkles-outline"
                    size={16}
                    color={colors.primary}
                  />
                  <Text
                    style={[styles.qualityTitleText, { color: colors.text }]}
                  >
                    Chất lượng phát:
                  </Text>
                </View>

                {Platform.OS === "ios" ? (
                  <Host
                    key={`picker-${isDark ? "dark" : "light"}-${colors.primary}`}
                    colorScheme={isDark ? "dark" : "light"}
                    seedColor={colors.primary}
                    style={styles.hostPickerContainer}
                  >
                    <Picker
                      modifiers={[pickerStyle("menu"), tint(colors.primary)]}
                      label={formatOptionLabel(activeVariant?.resolution)}
                      selection={activeStreamUrl || ""}
                      onSelectionChange={(selection) => {
                        if (!selection || typeof selection !== "string") return;
                        const target = movieDetail.video.variants.find(
                          (v) => v.url === selection,
                        );
                        if (target) {
                          handleSelectVariant(target);
                        }
                      }}
                    >
                      {movieDetail.video.variants.map((v, idx) => (
                        <SwiftUIText key={v.url} modifiers={[tag(v.url)]}>
                          {formatOptionLabel(v.resolution, idx)}
                        </SwiftUIText>
                      ))}
                    </Picker>
                  </Host>
                ) : (
                  <TouchableOpacity
                    activeOpacity={0.7}
                    style={[
                      styles.fallbackQualityBtn,
                      {
                        backgroundColor: colors.primaryAlpha,
                        borderColor: colors.primary,
                      },
                    ]}
                    onPress={() => {
                      const currentIdx = movieDetail.video.variants.findIndex(
                        (v) => v.url === activeStreamUrl,
                      );
                      const nextVariant =
                        movieDetail.video.variants[
                          (currentIdx + 1) % movieDetail.video.variants.length
                        ];
                      if (nextVariant) handleSelectVariant(nextVariant);
                    }}
                  >
                    <Text
                      style={[
                        styles.fallbackQualityText,
                        { color: colors.primary },
                      ]}
                    >
                      {formatOptionLabel(activeVariant?.resolution)}
                    </Text>
                    <Ionicons
                      name="chevron-down"
                      size={14}
                      color={colors.primary}
                    />
                  </TouchableOpacity>
                )}
              </View>
            ) : null}

            {/* Description Glass Box */}
            {movieDetail.fullDescription ? (
              <View
                style={[
                  styles.descCard,
                  {
                    backgroundColor: colors.card,
                    borderColor: colors.cardBorder,
                  },
                ]}
              >
                <Text style={[styles.descHeading, { color: colors.textMuted }]}>
                  TỔNG QUAN NỘI DUNG
                </Text>
                <Text
                  style={[styles.descText, { color: colors.textSecondary }]}
                >
                  {movieDetail.fullDescription}
                </Text>
              </View>
            ) : null}

            {/* Actors & Tags */}
            {movieDetail.tags.length > 0 ? (
              <View style={styles.tagsSection}>
                <Text style={[styles.sectionHeading, { color: colors.text }]}>
                  DIỄN VIÊN & THẺ LIÊN QUAN
                </Text>
                <ScrollView
                  horizontal
                  showsHorizontalScrollIndicator={false}
                  contentContainerStyle={styles.tagScroll}
                >
                  {movieDetail.tags.map((t, idx) => (
                    <TouchableOpacity
                      key={idx}
                      style={[
                        styles.tagChip,
                        {
                          backgroundColor: colors.card,
                          borderColor: colors.cardBorder,
                        },
                      ]}
                      activeOpacity={0.7}
                      onPress={() => handleTagPress(t)}
                    >
                      <Text
                        style={[
                          styles.tagChipText,
                          { color: colors.textSecondary },
                        ]}
                      >
                        #{t.name}
                      </Text>
                    </TouchableOpacity>
                  ))}
                </ScrollView>
              </View>
            ) : null}

            {/* Related Movies */}
            {movieDetail.related.length > 0 ? (
              <View style={styles.relatedSection}>
                <View style={styles.relatedHeader}>
                  <Text
                    style={[styles.relatedSectionTitle, { color: colors.text }]}
                  >
                    Đề Xuất Tương Tự
                  </Text>
                  <Text
                    style={[
                      styles.relatedSubtitle,
                      { color: colors.textSecondary },
                    ]}
                  >
                    Có thể bạn cũng thích
                  </Text>
                </View>
                <View style={styles.relatedGrid}>
                  {movieDetail.related.map((m, idx) => (
                    <MovieCard
                      key={`${m.url}-${idx}`}
                      movie={m}
                      numColumns={2}
                    />
                  ))}
                </View>
              </View>
            ) : null}
          </View>
        ) : null}
      </ScrollView>
      )}
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  navBar: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    paddingHorizontal: 16,
    paddingVertical: 10,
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
  navSpacer: {
    width: 38,
  },
  navBrandRow: {
    flexDirection: "row",
    alignItems: "center",
  },
  brandTitleSmall: {
    fontSize: 20,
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
    fontSize: 16,
    fontWeight: "800",
  },
  fullscreenPlayerContainer: {
    position: "absolute",
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
    width: "100%",
    height: "100%",
    zIndex: 99999,
    elevation: 99999,
    backgroundColor: "#000000",
  },
  playerContainer: {
    width: "100%",
    aspectRatio: 16 / 9,
    backgroundColor: "#000000",
    justifyContent: "center",
    alignItems: "center",
    borderBottomWidth: 1,
    borderBottomColor: "rgba(255, 255, 255, 0.08)",
  },
  videoPlayer: {
    width: "100%",
    height: "100%",
  },
  playerLoading: {
    alignItems: "center",
    gap: 10,
  },
  loadingStreamText: {
    color: "#8E92A2",
    fontSize: 13,
    fontWeight: "500",
  },
  playerError: {
    alignItems: "center",
    gap: 8,
  },
  errorStreamText: {
    color: "#FF2E74",
    fontSize: 13,
    fontWeight: "600",
  },
  scrollContent: {
    paddingBottom: 80,
  },
  detailLoader: {
    padding: 32,
    alignItems: "center",
    gap: 10,
  },
  loadingText: {
    color: "#8E92A2",
    fontSize: 13,
  },
  body: {
    padding: 16,
  },
  titleSection: {
    marginBottom: 16,
  },
  badgeRow: {
    flexDirection: "row",
    alignItems: "center",
    flexWrap: "wrap",
    gap: 6,
    marginBottom: 10,
  },
  appleTvBadge: {
    backgroundColor: "rgba(255, 255, 255, 0.12)",
    paddingHorizontal: 7,
    paddingVertical: 3,
    borderRadius: 5,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.15)",
  },
  appleTvBadgeText: {
    color: "#FFFFFF",
    fontSize: 9,
    fontWeight: "900",
    letterSpacing: 0.5,
  },
  codeBadge: {
    backgroundColor: "rgba(0, 229, 255, 0.15)",
    paddingHorizontal: 8,
    paddingVertical: 3,
    borderRadius: 5,
    borderWidth: 1,
    borderColor: "#00E5FF",
  },
  codeBadgeText: {
    color: "#00E5FF",
    fontSize: 10,
    fontWeight: "800",
  },
  metaBadge: {
    paddingHorizontal: 7,
    paddingVertical: 3,
    borderRadius: 5,
    borderWidth: 1,
  },
  metaBadgeText: {
    fontSize: 10,
    fontWeight: "800",
    letterSpacing: 0.5,
  },
  viewBadge: {
    flexDirection: "row",
    alignItems: "center",
    gap: 4,
    paddingHorizontal: 7,
    paddingVertical: 3,
    borderRadius: 5,
  },
  viewText: {
    fontSize: 10,
    fontWeight: "600",
  },
  movieTitle: {
    fontSize: 20,
    lineHeight: 28,
    fontWeight: "800",
    letterSpacing: -0.4,
  },
  appleActionRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 12,
    marginBottom: 20,
  },
  appleActionBtn: {
    flex: 1,
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
    gap: 6,
    paddingVertical: 12,
    borderRadius: 24,
    borderWidth: 1,
  },
  appleActionBtnText: {
    fontSize: 13,
    fontWeight: "700",
  },
  qualitySectionCard: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    marginBottom: 20,
    paddingHorizontal: 16,
    paddingVertical: 10,
    borderRadius: 16,
    borderWidth: 1,
  },
  qualityLabelRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
  },
  qualityTitleText: {
    fontSize: 14,
    fontWeight: "700",
  },
  hostPickerContainer: {
    minWidth: 140,
    height: 38,
    justifyContent: "center",
    alignItems: "flex-end",
  },
  fallbackQualityBtn: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    paddingHorizontal: 12,
    paddingVertical: 6,
    borderRadius: 12,
    borderWidth: 1,
  },
  fallbackQualityText: {
    fontSize: 13,
    fontWeight: "700",
  },
  descCard: {
    padding: 16,
    borderRadius: 16,
    borderWidth: 1,
    marginBottom: 20,
  },
  descHeading: {
    color: "#8E92A2",
    fontSize: 11,
    fontWeight: "800",
    letterSpacing: 0.8,
    marginBottom: 8,
    textTransform: "uppercase",
  },
  descText: {
    color: "#E0E2EC",
    fontSize: 14,
    lineHeight: 22,
    fontWeight: "400",
  },
  tagsSection: {
    marginBottom: 24,
  },
  sectionHeading: {
    color: "#8E92A2",
    fontSize: 11,
    fontWeight: "800",
    letterSpacing: 0.8,
    marginBottom: 10,
    textTransform: "uppercase",
  },
  tagScroll: {
    gap: 8,
    paddingVertical: 2,
  },
  tagChip: {
    backgroundColor: "rgba(255, 255, 255, 0.06)",
    paddingHorizontal: 14,
    paddingVertical: 7,
    borderRadius: 16,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.1)",
  },
  tagChipText: {
    color: "#00E5FF",
    fontSize: 12,
    fontWeight: "700",
  },
  relatedSection: {
    marginTop: 4,
  },
  relatedHeader: {
    marginBottom: 12,
  },
  relatedSectionTitle: {
    fontSize: 19,
    fontWeight: "800",
    color: "#FFFFFF",
    letterSpacing: -0.4,
  },
  relatedSubtitle: {
    fontSize: 12,
    fontWeight: "500",
    color: "#8E92A2",
    marginTop: 2,
  },
  relatedGrid: {
    flexDirection: "row",
    flexWrap: "wrap",
    justifyContent: "space-between",
  },
  resumeBanner: {
    position: "absolute",
    top: 12,
    left: 12,
    right: 12,
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    paddingHorizontal: 14,
    paddingVertical: 9,
    borderRadius: 14,
    borderWidth: 1,
    zIndex: 20,
    shadowColor: "#000",
    shadowOffset: { width: 0, height: 4 },
    shadowOpacity: 0.25,
    shadowRadius: 8,
    elevation: 6,
  },
  resumeBannerLeft: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
  },
  resumeBannerText: {
    fontSize: 13,
    fontWeight: "600",
  },
  restartBtn: {
    flexDirection: "row",
    alignItems: "center",
    gap: 4,
    paddingHorizontal: 10,
    paddingVertical: 5,
    borderRadius: 8,
  },
  restartBtnText: {
    fontSize: 12,
    fontWeight: "700",
  },
});
