/* eslint-disable react-hooks/refs */
/* eslint-disable react-hooks/immutability */
import { Variant } from "@/services/types";
import { Ionicons } from "@expo/vector-icons";
import * as Haptics from "expo-haptics";
import { LinearGradient } from "expo-linear-gradient";
import { VideoContentFit, VideoPlayer, VideoView } from "expo-video";
import React, { useCallback, useEffect, useRef, useState } from "react";
import {
  ActivityIndicator,
  Animated,
  Dimensions,
  GestureResponderEvent,
  Platform,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from "react-native";
import { useSafeAreaInsets } from "react-native-safe-area-context";

interface NetflixPlayerProps {
  player: VideoPlayer;
  title?: string | null;
  code?: string | null;
  activeVariant?: Variant | null;
  variants?: Variant[];
  onSelectVariant?: (variant: Variant) => void;
  onBack?: () => void;
  showResumeBanner?: boolean;
  savedResumeTime?: number | null;
  onRestartFromBeginning?: () => void;
  onDismissResumeBanner?: () => void;
  isFullscreen: boolean;
  onToggleFullscreen: () => void;
}

const SPEED_OPTIONS = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

function formatTime(sec: number): string {
  if (isNaN(sec) || sec < 0) return "00:00";
  const s = Math.floor(sec);
  const m = Math.floor(s / 60);
  const h = Math.floor(m / 60);
  const remM = m % 60;
  const remS = s % 60;

  if (h > 0) {
    return `${h}:${remM.toString().padStart(2, "0")}:${remS.toString().padStart(2, "0")}`;
  }
  return `${remM.toString().padStart(2, "0")}:${remS.toString().padStart(2, "0")}`;
}

export function NetflixPlayer({
  player,
  title,
  code,
  activeVariant,
  variants = [],
  onSelectVariant,
  onBack,
  showResumeBanner,
  savedResumeTime,
  onRestartFromBeginning,
  onDismissResumeBanner,
  isFullscreen,
  onToggleFullscreen,
}: NetflixPlayerProps) {
  const insets = useSafeAreaInsets();
  const videoRef = useRef<VideoView>(null);

  // Playback state
  const [isPlaying, setIsPlaying] = useState<boolean>(() => {
    try {
      return player?.playing ?? true;
    } catch {
      return true;
    }
  });
  const [currentTime, setCurrentTime] = useState<number>(() => {
    try {
      return player?.currentTime ?? 0;
    } catch {
      return 0;
    }
  });
  const [duration, setDuration] = useState<number>(() => {
    try {
      return player?.duration ?? 0;
    } catch {
      return 0;
    }
  });
  const [isBuffering, setIsBuffering] = useState<boolean>(false);
  const [isMuted, setIsMuted] = useState<boolean>(() => {
    try {
      return player?.muted ?? false;
    } catch {
      return false;
    }
  });
  const [currentSpeed, setCurrentSpeed] = useState<number>(() => {
    try {
      return player?.playbackRate ?? 1.0;
    } catch {
      return 1.0;
    }
  });
  const [contentFit, setContentFit] = useState<VideoContentFit>("contain");
  const [showRemainingTime, setShowRemainingTime] = useState<boolean>(true);

  // Overlay Controls State
  const [controlsVisible, setControlsVisible] = useState<boolean>(true);
  const [isLocked, setIsLocked] = useState<boolean>(false);
  const [showSpeedModal, setShowSpeedModal] = useState<boolean>(false);

  // Scrubbing state
  const [isScrubbing, setIsScrubbing] = useState<boolean>(false);
  const [scrubTime, setScrubTime] = useState<number>(0);
  const [scrubberWidth, setScrubberWidth] = useState<number>(0);

  // Double tap quick seek ripple animations
  const [doubleTapSide, setDoubleTapSide] = useState<"left" | "right" | null>(
    null
  );
  const rippleOpacity = useRef(new Animated.Value(0)).current;
  const rippleScale = useRef(new Animated.Value(0.7)).current;

  // Active state refs to completely eliminate stale closures in timer callbacks
  const isScrubbingRef = useRef<boolean>(false);
  const isPlayingRef = useRef<boolean>(isPlaying);
  const isModalOpenRef = useRef<boolean>(false);
  const controlsVisibleRef = useRef<boolean>(true);
  const hideTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const singleTapTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const layoutWidthRef = useRef<number>(Dimensions.get("window").width);
  const lastTapRef = useRef<{ time: number; side: "left" | "right" | "center" }>(
    { time: 0, side: "center" }
  );

  // Fade animation for controls
  const controlsOpacity = useRef(new Animated.Value(1)).current;

  // Synchronous query for current playback status
  const getIsPlayingNow = useCallback(() => {
    try {
      if (player && typeof player.playing === "boolean") {
        return player.playing;
      }
    } catch {
      // fallback
    }
    return isPlayingRef.current;
  }, [player]);

  const clearHideTimer = useCallback(() => {
    if (hideTimerRef.current) {
      clearTimeout(hideTimerRef.current);
      hideTimerRef.current = null;
    }
  }, []);

  // Controls Visibility management
  const hideControls = useCallback(
    (force = false) => {
      clearHideTimer();
      if (!force) {
        if (
          isScrubbingRef.current ||
          isModalOpenRef.current ||
          !getIsPlayingNow()
        ) {
          return;
        }
      }
      controlsVisibleRef.current = false;
      Animated.timing(controlsOpacity, {
        toValue: 0,
        duration: 260,
        useNativeDriver: true,
      }).start(() => {
        setControlsVisible(false);
      });
    },
    [clearHideTimer, controlsOpacity, getIsPlayingNow]
  );

  const resetHideTimer = useCallback(() => {
    clearHideTimer();
    if (
      !isScrubbingRef.current &&
      !isModalOpenRef.current &&
      getIsPlayingNow()
    ) {
      hideTimerRef.current = setTimeout(() => {
        hideControls(false);
      }, 3500);
    }
  }, [clearHideTimer, getIsPlayingNow, hideControls]);

  const showControls = useCallback(() => {
    controlsVisibleRef.current = true;
    setControlsVisible(true);
    Animated.timing(controlsOpacity, {
      toValue: 1,
      duration: 200,
      useNativeDriver: true,
    }).start();
    resetHideTimer();
  }, [controlsOpacity, resetHideTimer]);

  const toggleControls = useCallback(() => {
    if (controlsVisibleRef.current) {
      hideControls(true);
    } else {
      showControls();
    }
  }, [hideControls, showControls]);

  // Initial mount auto-hide check
  useEffect(() => {
    resetHideTimer();
    return () => {
      clearHideTimer();
      if (singleTapTimerRef.current) {
        clearTimeout(singleTapTimerRef.current);
      }
    };
  }, [resetHideTimer, clearHideTimer]);

  // Subscribe to player events
  useEffect(() => {
    if (!player) return;

    const timeSub = player.addListener("timeUpdate", (payload) => {
      if (!isScrubbingRef.current) {
        setCurrentTime(payload.currentTime);
      }
      try {
        if (player.duration > 0) {
          setDuration(player.duration);
        }
      } catch {
        // ignore
      }
      // If time advances, video is definitely playing
      if (!isPlayingRef.current && getIsPlayingNow()) {
        isPlayingRef.current = true;
        setIsPlaying(true);
        resetHideTimer();
      }
    });

    const playSub = player.addListener("playingChange", (payload) => {
      isPlayingRef.current = payload.isPlaying;
      setIsPlaying(payload.isPlaying);
      if (payload.isPlaying) {
        resetHideTimer();
      } else {
        clearHideTimer();
        showControls();
      }
    });

    const statusSub = player.addListener("statusChange", (payload) => {
      const isBuffering = payload.status === "loading";
      setIsBuffering(isBuffering);
      if (payload.status === "readyToPlay" && getIsPlayingNow()) {
        resetHideTimer();
      }
    });

    return () => {
      try {
        timeSub?.remove();
        playSub?.remove();
        statusSub?.remove();
      } catch {
        // ignore
      }
    };
  }, [player, getIsPlayingNow, resetHideTimer, clearHideTimer, showControls]);

  // Double tap quick seek
  const triggerDoubleTapRipple = (side: "left" | "right") => {
    setDoubleTapSide(side);
    rippleOpacity.setValue(1);
    rippleScale.setValue(0.7);

    Animated.parallel([
      Animated.timing(rippleOpacity, {
        toValue: 0,
        duration: 500,
        useNativeDriver: true,
      }),
      Animated.spring(rippleScale, {
        toValue: 1.15,
        friction: 5,
        useNativeDriver: true,
      }),
    ]).start(() => {
      setDoubleTapSide(null);
    });
  };

  const handleSeekBy = (seconds: number) => {
    if (Platform.OS !== "web") {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    }
    try {
      if (typeof player.seekBy === "function") {
        player.seekBy(seconds);
      } else {
        player.currentTime = Math.max(
          0,
          Math.min(player.currentTime + seconds, duration)
        );
      }
      setCurrentTime((prev) =>
        Math.max(0, Math.min(prev + seconds, duration))
      );
    } catch {
      // ignore
    }
    resetHideTimer();
  };

  // Surface touch handler
  const handleSurfacePress = (event: GestureResponderEvent) => {
    if (isLocked) return;

    const { locationX } = event.nativeEvent;
    const width = layoutWidthRef.current || Dimensions.get("window").width;
    const now = Date.now();
    const isLeft = locationX < width * 0.35;
    const isRight = locationX > width * 0.65;
    const side: "left" | "right" | "center" = isLeft
      ? "left"
      : isRight
      ? "right"
      : "center";

    // Double tap detected on left or right side
    if (
      side !== "center" &&
      now - lastTapRef.current.time < 300 &&
      lastTapRef.current.side === side
    ) {
      // Cancel pending single tap toggle!
      if (singleTapTimerRef.current) {
        clearTimeout(singleTapTimerRef.current);
        singleTapTimerRef.current = null;
      }
      lastTapRef.current = { time: 0, side: "center" };
      if (side === "left") {
        handleSeekBy(-10);
        triggerDoubleTapRipple("left");
      } else {
        handleSeekBy(10);
        triggerDoubleTapRipple("right");
      }
      return;
    }

    // Record tap for single tap timeout
    lastTapRef.current = { time: now, side };
    if (singleTapTimerRef.current) {
      clearTimeout(singleTapTimerRef.current);
    }
    singleTapTimerRef.current = setTimeout(() => {
      singleTapTimerRef.current = null;
      toggleControls();
    }, 260);
  };

  // Play/Pause Toggle
  const handleTogglePlay = () => {
    if (Platform.OS !== "web") {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    }
    try {
      if (isPlaying) {
        player.pause();
        isPlayingRef.current = false;
        setIsPlaying(false);
        clearHideTimer();
        showControls();
      } else {
        player.play();
        isPlayingRef.current = true;
        setIsPlaying(true);
        resetHideTimer();
      }
    } catch {
      // ignore
    }
  };

  // Mute Toggle
  const handleToggleMute = () => {
    if (Platform.OS !== "web") {
      Haptics.selectionAsync();
    }
    try {
      const nextMuted = !isMuted;
      player.muted = nextMuted;
      setIsMuted(nextMuted);
    } catch {
      // ignore
    }
    resetHideTimer();
  };

  // Content Fit Toggle
  const handleToggleFit = () => {
    if (Platform.OS !== "web") {
      Haptics.selectionAsync();
    }
    setContentFit((prev) => (prev === "contain" ? "cover" : "contain"));
    resetHideTimer();
  };

  // Scrubber Touch Handlers
  const handleScrubberTouch = (e: GestureResponderEvent) => {
    if (scrubberWidth <= 0 || duration <= 0) return;
    const x = Math.max(0, Math.min(e.nativeEvent.locationX, scrubberWidth));
    const ratio = x / scrubberWidth;
    const target = ratio * duration;
    setScrubTime(target);
    setCurrentTime(target);
  };

  const handleScrubStart = (e: GestureResponderEvent) => {
    setIsScrubbing(true);
    isScrubbingRef.current = true;
    clearHideTimer();
    handleScrubberTouch(e);
  };

  const handleScrubMove = (e: GestureResponderEvent) => {
    handleScrubberTouch(e);
  };

  const handleScrubEnd = () => {
    setIsScrubbing(false);
    isScrubbingRef.current = false;
    try {
      player.currentTime = scrubTime;
    } catch {
      // ignore
    }
    resetHideTimer();
  };

  // Modal handlers that synchronize with auto-hide timer
  const handleOpenSpeedModal = () => {
    if (Platform.OS !== "web") Haptics.selectionAsync();
    clearHideTimer();
    isModalOpenRef.current = true;
    setShowSpeedModal(true);
  };

  const handleCloseSpeedModal = () => {
    isModalOpenRef.current = false;
    setShowSpeedModal(false);
    resetHideTimer();
  };

  // Lock / Unlock Screen
  const handleToggleLock = () => {
    if (Platform.OS !== "web") {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Warning);
    }
    setIsLocked((prev) => {
      const next = !prev;
      if (next) {
        setControlsVisible(false);
        controlsVisibleRef.current = false;
        clearHideTimer();
      } else {
        setControlsVisible(true);
        controlsVisibleRef.current = true;
        resetHideTimer();
      }
      return next;
    });
  };

  const progressRatio =
    duration > 0
      ? Math.max(
          0,
          Math.min((isScrubbing ? scrubTime : currentTime) / duration, 1)
        )
      : 0;

  const horizontalInset = isFullscreen
    ? Math.max(insets.left, insets.right, 24)
    : 10;
  const topInset = isFullscreen ? Math.max(insets.top, 14) : 8;
  const bottomInset = isFullscreen ? Math.max(insets.bottom, 14) : 6;

  return (
    <View
      style={styles.container}
      onLayout={(e) => {
        layoutWidthRef.current = e.nativeEvent.layout.width;
      }}
    >
      {/* 1. Underlying Video View */}
      <VideoView
        ref={videoRef}
        style={StyleSheet.absoluteFill}
        player={player}
        nativeControls={false}
        allowsPictureInPicture={true}
        startsPictureInPictureAutomatically={true}
        contentFit={contentFit}
      />

      {/* 2. Interactive Surface Gesture Layer (Receives taps when controls are hidden) */}
      <Pressable
        style={StyleSheet.absoluteFill}
        onPress={handleSurfacePress}
      />

      {/* Ripple Feedback Overlay for Quick Seek */}
      <View style={StyleSheet.absoluteFill} pointerEvents="none">
        {doubleTapSide === "left" && (
          <Animated.View
            style={[
              styles.doubleTapRipple,
              styles.doubleTapLeft,
              {
                opacity: rippleOpacity,
                transform: [{ scale: rippleScale }],
              },
            ]}
          >
            <View
              style={[
                styles.rippleCircle,
                isFullscreen && styles.rippleCircleFullscreen,
              ]}
            >
              <Ionicons
                name="play-back"
                size={isFullscreen ? 32 : 22}
                color="#FFFFFF"
              />
              <Text
                style={[
                  styles.rippleText,
                  isFullscreen && styles.rippleTextFullscreen,
                ]}
              >
                -10s
              </Text>
            </View>
          </Animated.View>
        )}

        {doubleTapSide === "right" && (
          <Animated.View
            style={[
              styles.doubleTapRipple,
              styles.doubleTapRight,
              {
                opacity: rippleOpacity,
                transform: [{ scale: rippleScale }],
              },
            ]}
          >
            <View
              style={[
                styles.rippleCircle,
                isFullscreen && styles.rippleCircleFullscreen,
              ]}
            >
              <Ionicons
                name="play-forward"
                size={isFullscreen ? 32 : 22}
                color="#FFFFFF"
              />
              <Text
                style={[
                  styles.rippleText,
                  isFullscreen && styles.rippleTextFullscreen,
                ]}
              >
                +10s
              </Text>
            </View>
          </Animated.View>
        )}
      </View>

      {/* 3. Screen Locked Floating Pill */}
      {isLocked && (
        <View style={styles.lockedContainer} pointerEvents="box-none">
          <TouchableOpacity
            style={[
              styles.unlockPill,
              isFullscreen && styles.unlockPillFullscreen,
            ]}
            onPress={handleToggleLock}
            activeOpacity={0.8}
          >
            <Ionicons name="lock-closed" size={15} color="#FFFFFF" />
            <Text style={styles.unlockPillText}>
              {isFullscreen
                ? "Màn hình đã khóa • Chạm để mở khóa"
                : "Đã khóa • Mở"}
            </Text>
          </TouchableOpacity>
        </View>
      )}

      {/* 4. Netflix Cinematic Controls Overlay */}
      {!isLocked && (
        <Animated.View
          style={[
            StyleSheet.absoluteFill,
            {
              opacity: controlsOpacity,
            },
          ]}
          pointerEvents={controlsVisible ? "box-none" : "none"}
        >
          {/* Surface Backdrop Pressable to tap-to-hide or double-tap-to-seek when controls are showing */}
          <Pressable
            style={StyleSheet.absoluteFill}
            onPress={handleSurfacePress}
          />
          {/* Top Gradient */}
          <LinearGradient
            colors={[
              "rgba(0, 0, 0, 0.85)",
              "rgba(0, 0, 0, 0.35)",
              "transparent",
            ]}
            style={[
              styles.topGradient,
              isFullscreen && styles.topGradientFullscreen,
            ]}
            pointerEvents="none"
          />

          {/* Bottom Gradient */}
          <LinearGradient
            colors={[
              "transparent",
              "rgba(0, 0, 0, 0.45)",
              "rgba(0, 0, 0, 0.92)",
            ]}
            style={[
              styles.bottomGradient,
              isFullscreen && styles.bottomGradientFullscreen,
            ]}
            pointerEvents="none"
          />

          {/* Top Bar Header */}
          <View
            style={[
              styles.topBar,
              {
                paddingTop: topInset,
                paddingHorizontal: horizontalInset,
              },
            ]}
          >
            <View style={styles.topBarLeft}>
              {/* In Fullscreen mode: Back button exits fullscreen */}
              {isFullscreen ? (
                <TouchableOpacity
                  style={[styles.topIconBtn, styles.topIconBtnFullscreen]}
                  onPress={onToggleFullscreen}
                  activeOpacity={0.7}
                  hitSlop={{ top: 12, bottom: 12, left: 12, right: 12 }}
                >
                  <Ionicons name="chevron-back" size={22} color="#FFFFFF" />
                </TouchableOpacity>
              ) : null}

              <View style={styles.titleInfoCol}>
                {code ? (
                  <View style={styles.codeBadge}>
                    <Text style={styles.codeBadgeText}>{code}</Text>
                  </View>
                ) : null}
                <Text
                  style={[
                    styles.videoTitle,
                    isFullscreen && styles.videoTitleFullscreen,
                  ]}
                  numberOfLines={1}
                >
                  {title || "Đang phát video"}
                </Text>
              </View>
            </View>

            <View style={styles.topBarRight}>
              {/* Aspect Ratio / Zoom Fit */}
              <TouchableOpacity
                style={[
                  styles.topIconBtn,
                  isFullscreen && styles.topIconBtnFullscreen,
                ]}
                onPress={handleToggleFit}
                activeOpacity={0.7}
              >
                <Ionicons
                  name={contentFit === "cover" ? "contract" : "expand"}
                  size={isFullscreen ? 18 : 15}
                  color="#FFFFFF"
                />
              </TouchableOpacity>

              {/* Mute Toggle */}
              <TouchableOpacity
                style={[
                  styles.topIconBtn,
                  isFullscreen && styles.topIconBtnFullscreen,
                ]}
                onPress={handleToggleMute}
                activeOpacity={0.7}
              >
                <Ionicons
                  name={isMuted ? "volume-mute" : "volume-high"}
                  size={isFullscreen ? 18 : 16}
                  color="#FFFFFF"
                />
              </TouchableOpacity>
            </View>
          </View>

          {/* Center Playback Trio */}
          <View
            style={[
              styles.centerTrioContainer,
              isFullscreen && styles.centerTrioFullscreen,
            ]}
            pointerEvents="box-none"
          >
            {/* 10s Replay Button */}
            <TouchableOpacity
              style={[
                styles.seekCircleBtn,
                isFullscreen && styles.seekCircleBtnFullscreen,
              ]}
              onPress={() => handleSeekBy(-10)}
              activeOpacity={0.75}
            >
              <Ionicons
                name="play-back"
                size={isFullscreen ? 26 : 18}
                color="#FFFFFF"
              />
              <Text
                style={[
                  styles.seekBtnNumber,
                  isFullscreen && styles.seekBtnNumberFullscreen,
                ]}
              >
                10
              </Text>
            </TouchableOpacity>

            {/* Giant Center Play / Pause / Buffering Button */}
            <TouchableOpacity
              style={[
                styles.mainPlayCircle,
                isFullscreen && styles.mainPlayCircleFullscreen,
              ]}
              onPress={handleTogglePlay}
              activeOpacity={0.8}
            >
              {isBuffering ? (
                <ActivityIndicator
                  size={isFullscreen ? "large" : "small"}
                  color="#E50914"
                />
              ) : (
                <Ionicons
                  name={isPlaying ? "pause" : "play"}
                  size={isFullscreen ? 36 : 24}
                  color="#FFFFFF"
                  style={!isPlaying ? { marginLeft: isFullscreen ? 4 : 2 } : undefined}
                />
              )}
            </TouchableOpacity>

            {/* 10s Forward Button */}
            <TouchableOpacity
              style={[
                styles.seekCircleBtn,
                isFullscreen && styles.seekCircleBtnFullscreen,
              ]}
              onPress={() => handleSeekBy(10)}
              activeOpacity={0.75}
            >
              <Ionicons
                name="play-forward"
                size={isFullscreen ? 26 : 18}
                color="#FFFFFF"
              />
              <Text
                style={[
                  styles.seekBtnNumber,
                  isFullscreen && styles.seekBtnNumberFullscreen,
                ]}
              >
                10
              </Text>
            </TouchableOpacity>
          </View>

          {/* Resume Banner */}
          {showResumeBanner && savedResumeTime && (
            <View
              style={[
                styles.resumeContainer,
                isFullscreen && styles.resumeContainerFullscreen,
              ]}
            >
              <View style={styles.resumeCard}>
                <Ionicons name="play-forward" size={13} color="#E50914" />
                <Text style={styles.resumeText}>
                  Tiếp tục từ{" "}
                  <Text style={styles.resumeTimeText}>
                    {formatTime(savedResumeTime)}
                  </Text>
                </Text>
                <TouchableOpacity
                  style={styles.resumeRestartBtn}
                  onPress={onRestartFromBeginning}
                  activeOpacity={0.75}
                >
                  <Ionicons name="refresh" size={11} color="#FFFFFF" />
                  <Text style={styles.resumeRestartText}>Xem từ đầu</Text>
                </TouchableOpacity>
                {onDismissResumeBanner && (
                  <TouchableOpacity
                    style={styles.resumeDismissBtn}
                    onPress={onDismissResumeBanner}
                    hitSlop={{ top: 8, bottom: 8, left: 8, right: 8 }}
                  >
                    <Ionicons name="close" size={13} color="#A3A3A3" />
                  </TouchableOpacity>
                )}
              </View>
            </View>
          )}

          {/* Bottom Bar: Scrubber + Action Items */}
          <View
            style={[
              styles.bottomBar,
              {
                paddingBottom: bottomInset,
                paddingHorizontal: horizontalInset,
              },
            ]}
          >
            {/* Scrubber Preview Floating Badge */}
            {isScrubbing && (
              <View
                style={[
                  styles.scrubberPreviewBadge,
                  {
                    left: Math.max(
                      10,
                      Math.min(
                        progressRatio * scrubberWidth - 30,
                        scrubberWidth - 60
                      )
                    ),
                  },
                ]}
              >
                <Text style={styles.scrubberPreviewText}>
                  {formatTime(scrubTime)}
                </Text>
              </View>
            )}

            {/* Touch-enabled Progress Bar */}
            <View
              style={styles.scrubberContainer}
              onLayout={(e) => setScrubberWidth(e.nativeEvent.layout.width)}
              onStartShouldSetResponder={() => true}
              onMoveShouldSetResponder={() => true}
              onResponderGrant={handleScrubStart}
              onResponderMove={handleScrubMove}
              onResponderRelease={handleScrubEnd}
            >
              <View style={styles.scrubberTrack}>
                <View
                  style={[
                    styles.scrubberFill,
                    {
                      width: `${progressRatio * 100}%`,
                      backgroundColor: "#E50914",
                    },
                  ]}
                />
              </View>
              {/* Scrubbing Thumb */}
              <View
                style={[
                  styles.scrubberThumb,
                  isScrubbing && styles.scrubberThumbActive,
                  isFullscreen && styles.scrubberThumbFullscreen,
                  {
                    left: `${progressRatio * 100}%`,
                  },
                ]}
              />
            </View>

            {/* Time Indicators Row & Bottom Actions */}
            {isFullscreen ? (
              <>
                <View style={styles.timeRow}>
                  <Text style={styles.timeTextFullscreen}>
                    {formatTime(isScrubbing ? scrubTime : currentTime)}
                  </Text>
                  <TouchableOpacity
                    onPress={() => setShowRemainingTime((prev) => !prev)}
                    activeOpacity={0.7}
                  >
                    <Text style={styles.timeTextFullscreen}>
                      {showRemainingTime
                        ? `-${formatTime(Math.max(0, duration - currentTime))}`
                        : formatTime(duration)}
                    </Text>
                  </TouchableOpacity>
                </View>

                {/* Bottom Actions Row (Fullscreen) */}
                <View style={styles.bottomActionsRow}>
                  {/* Lock Screen */}
                  <TouchableOpacity
                    style={styles.bottomActionItem}
                    onPress={handleToggleLock}
                    activeOpacity={0.7}
                  >
                    <Ionicons
                      name="lock-open-outline"
                      size={18}
                      color="#FFFFFF"
                    />
                    <Text style={styles.bottomActionText}>Khóa</Text>
                  </TouchableOpacity>

                  {/* Speed Selector */}
                  <TouchableOpacity
                    style={styles.bottomActionItem}
                    onPress={handleOpenSpeedModal}
                    activeOpacity={0.7}
                  >
                    <Ionicons
                      name="speedometer-outline"
                      size={18}
                      color="#FFFFFF"
                    />
                    <Text style={styles.bottomActionText}>
                      Tốc độ ({currentSpeed}x)
                    </Text>
                  </TouchableOpacity>

                  {/* Exit Fullscreen Toggle */}
                  <TouchableOpacity
                    style={styles.bottomActionItem}
                    onPress={onToggleFullscreen}
                    activeOpacity={0.7}
                  >
                    <Ionicons
                      name="contract-outline"
                      size={19}
                      color="#FFFFFF"
                    />
                    <Text style={styles.bottomActionText}>Thu nhỏ</Text>
                  </TouchableOpacity>
                </View>
              </>
            ) : (
              /* Inline Compact Bottom Row */
              <View style={styles.inlineBottomRow}>
                <View style={styles.inlineTimeWrap}>
                  <Text style={styles.inlineTimeText}>
                    {formatTime(isScrubbing ? scrubTime : currentTime)}
                  </Text>
                  <Text style={styles.inlineTimeDivider}>/</Text>
                  <TouchableOpacity
                    onPress={() => setShowRemainingTime((prev) => !prev)}
                    activeOpacity={0.7}
                  >
                    <Text style={styles.inlineTimeText}>
                      {showRemainingTime
                        ? `-${formatTime(Math.max(0, duration - currentTime))}`
                        : formatTime(duration)}
                    </Text>
                  </TouchableOpacity>
                </View>

                <View style={styles.inlineActionsWrap}>
                  {/* Lock Screen Button */}
                  <TouchableOpacity
                    style={styles.inlineActionBtn}
                    onPress={handleToggleLock}
                    activeOpacity={0.7}
                  >
                    <Ionicons
                      name="lock-open-outline"
                      size={15}
                      color="#FFFFFF"
                    />
                  </TouchableOpacity>

                  {/* Speed Selector */}
                  <TouchableOpacity
                    style={styles.inlineActionBtn}
                    onPress={handleOpenSpeedModal}
                    activeOpacity={0.7}
                  >
                    <Text style={styles.inlineSpeedText}>{currentSpeed}x</Text>
                  </TouchableOpacity>

                  {/* Enter Fullscreen Button */}
                  <TouchableOpacity
                    style={styles.inlineActionBtn}
                    onPress={onToggleFullscreen}
                    activeOpacity={0.7}
                  >
                    <Ionicons
                      name="scan-outline"
                      size={16}
                      color="#FFFFFF"
                    />
                  </TouchableOpacity>
                </View>
              </View>
            )}
          </View>
        </Animated.View>
      )}

      {/* Speed Selector In-Player Sheet */}
      {showSpeedModal && (
        <View
          style={[
            styles.sheetBackdrop,
            isFullscreen && styles.sheetBackdropFullscreen,
          ]}
        >
          <Pressable
            style={StyleSheet.absoluteFill}
            onPress={handleCloseSpeedModal}
          />
          <View
            style={[
              styles.sheetCard,
              isFullscreen && styles.sheetCardLandscape,
            ]}
          >
            <View style={styles.modalHeader}>
              <View style={styles.modalHeaderTitleRow}>
                <Ionicons name="speedometer-outline" size={17} color="#E50914" />
                <Text style={styles.modalTitle}>Tốc độ phát</Text>
              </View>
              <TouchableOpacity
                onPress={handleCloseSpeedModal}
                hitSlop={{ top: 10, bottom: 10, left: 10, right: 10 }}
              >
                <Ionicons name="close" size={20} color="#A3A3A3" />
              </TouchableOpacity>
            </View>
            <ScrollView
              style={[
                styles.sheetScroll,
                isFullscreen && styles.sheetScrollLandscape,
              ]}
              showsVerticalScrollIndicator={false}
            >
              <View style={styles.optionsList}>
                {SPEED_OPTIONS.map((rate) => {
                  const isSelected = currentSpeed === rate;
                  return (
                    <TouchableOpacity
                      key={rate}
                      style={[
                        styles.optionRow,
                        isSelected && styles.optionRowSelected,
                      ]}
                      onPress={() => {
                        if (Platform.OS !== "web") Haptics.selectionAsync();
                        try {
                          player.playbackRate = rate;
                          setCurrentSpeed(rate);
                        } catch {
                          // ignore
                        }
                        handleCloseSpeedModal();
                      }}
                      activeOpacity={0.7}
                    >
                      <Text
                        style={[
                          styles.optionLabel,
                          isSelected && { color: "#E50914", fontWeight: "800" },
                        ]}
                      >
                        {rate === 1.0 ? "Bình thường (1.0x)" : `${rate}x`}
                      </Text>
                      {isSelected && (
                        <Ionicons
                          name="checkmark-circle"
                          size={17}
                          color="#E50914"
                        />
                      )}
                    </TouchableOpacity>
                  );
                })}
              </View>
            </ScrollView>
          </View>
        </View>
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    width: "100%",
    height: "100%",
    backgroundColor: "#000000",
    position: "relative",
    justifyContent: "center",
    alignItems: "center",
    overflow: "hidden",
  },
  topGradient: {
    position: "absolute",
    top: 0,
    left: 0,
    right: 0,
    height: 60,
  },
  topGradientFullscreen: {
    height: 110,
  },
  bottomGradient: {
    position: "absolute",
    bottom: 0,
    left: 0,
    right: 0,
    height: 70,
  },
  bottomGradientFullscreen: {
    height: 130,
  },
  topBar: {
    position: "absolute",
    top: 0,
    left: 0,
    right: 0,
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    zIndex: 10,
  },
  topBarLeft: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
    flex: 1,
    paddingRight: 8,
  },
  topBarRight: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
  },
  topIconBtn: {
    width: 28,
    height: 28,
    borderRadius: 14,
    backgroundColor: "rgba(0, 0, 0, 0.45)",
    alignItems: "center",
    justifyContent: "center",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.15)",
  },
  topIconBtnFullscreen: {
    width: 36,
    height: 36,
    borderRadius: 18,
  },
  titleInfoCol: {
    flex: 1,
    gap: 2,
  },
  codeBadge: {
    alignSelf: "flex-start",
    paddingHorizontal: 5,
    paddingVertical: 1,
    borderRadius: 3,
    backgroundColor: "#E50914",
  },
  codeBadgeText: {
    color: "#FFFFFF",
    fontSize: 9,
    fontWeight: "900",
    letterSpacing: 0.3,
  },
  videoTitle: {
    color: "#FFFFFF",
    fontSize: 11.5,
    fontWeight: "700",
  },
  videoTitleFullscreen: {
    fontSize: 14,
    fontWeight: "800",
  },
  qualityBtnPill: {
    paddingHorizontal: 8,
    paddingVertical: 4,
    borderRadius: 14,
    backgroundColor: "rgba(0, 0, 0, 0.45)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.15)",
    flexDirection: "row",
    alignItems: "center",
    gap: 3,
  },
  qualityBtnPillFullscreen: {
    paddingHorizontal: 10,
    paddingVertical: 6,
    borderRadius: 16,
    gap: 4,
  },
  qualityPillText: {
    color: "#FFFFFF",
    fontSize: 10,
    fontWeight: "800",
  },
  qualityPillTextFullscreen: {
    fontSize: 12,
  },
  centerTrioContainer: {
    position: "absolute",
    left: 0,
    right: 0,
    top: "30%",
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "center",
    gap: 28,
    zIndex: 10,
  },
  centerTrioFullscreen: {
    top: "36%",
    gap: 56,
  },
  seekCircleBtn: {
    width: 40,
    height: 40,
    borderRadius: 20,
    backgroundColor: "rgba(0, 0, 0, 0.5)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.2)",
    alignItems: "center",
    justifyContent: "center",
    position: "relative",
  },
  seekCircleBtnFullscreen: {
    width: 52,
    height: 52,
    borderRadius: 26,
  },
  seekBtnNumber: {
    position: "absolute",
    color: "#FFFFFF",
    fontSize: 8,
    fontWeight: "900",
    bottom: 5,
  },
  seekBtnNumberFullscreen: {
    fontSize: 10,
    bottom: 7,
  },
  mainPlayCircle: {
    width: 54,
    height: 54,
    borderRadius: 27,
    backgroundColor: "rgba(0, 0, 0, 0.65)",
    borderWidth: 1.5,
    borderColor: "rgba(255, 255, 255, 0.3)",
    alignItems: "center",
    justifyContent: "center",
    shadowColor: "#000000",
    shadowOffset: { width: 0, height: 3 },
    shadowOpacity: 0.5,
    shadowRadius: 8,
    elevation: 8,
  },
  mainPlayCircleFullscreen: {
    width: 72,
    height: 72,
    borderRadius: 36,
  },
  doubleTapRipple: {
    position: "absolute",
    top: "25%",
    width: 90,
    height: 90,
    justifyContent: "center",
    alignItems: "center",
    zIndex: 8,
  },
  doubleTapLeft: {
    left: "10%",
  },
  doubleTapRight: {
    right: "10%",
  },
  rippleCircle: {
    width: 70,
    height: 70,
    borderRadius: 35,
    backgroundColor: "rgba(229, 9, 20, 0.4)",
    alignItems: "center",
    justifyContent: "center",
    gap: 2,
    borderWidth: 1.5,
    borderColor: "#E50914",
  },
  rippleCircleFullscreen: {
    width: 90,
    height: 90,
    borderRadius: 45,
  },
  rippleText: {
    color: "#FFFFFF",
    fontSize: 10.5,
    fontWeight: "900",
  },
  rippleTextFullscreen: {
    fontSize: 12,
  },
  resumeContainer: {
    position: "absolute",
    bottom: 48,
    left: 10,
    right: 10,
    alignItems: "center",
    zIndex: 12,
  },
  resumeContainerFullscreen: {
    bottom: 80,
  },
  resumeCard: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    backgroundColor: "rgba(18, 18, 22, 0.94)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.15)",
    paddingHorizontal: 10,
    paddingVertical: 5,
    borderRadius: 16,
  },
  resumeText: {
    color: "#D4D4D4",
    fontSize: 11,
    fontWeight: "500",
  },
  resumeTimeText: {
    color: "#FFFFFF",
    fontWeight: "800",
  },
  resumeRestartBtn: {
    flexDirection: "row",
    alignItems: "center",
    gap: 3,
    backgroundColor: "rgba(229, 9, 20, 0.85)",
    paddingHorizontal: 7,
    paddingVertical: 2,
    borderRadius: 10,
    marginLeft: 3,
  },
  resumeRestartText: {
    color: "#FFFFFF",
    fontSize: 10,
    fontWeight: "700",
  },
  resumeDismissBtn: {
    padding: 2,
    marginLeft: 3,
  },
  bottomBar: {
    position: "absolute",
    bottom: 0,
    left: 0,
    right: 0,
    zIndex: 10,
  },
  scrubberContainer: {
    height: 18,
    justifyContent: "center",
    position: "relative",
  },
  scrubberTrack: {
    height: 3,
    backgroundColor: "rgba(255, 255, 255, 0.28)",
    borderRadius: 2,
    overflow: "hidden",
  },
  scrubberFill: {
    height: "100%",
    borderRadius: 2,
  },
  scrubberThumb: {
    position: "absolute",
    top: 4,
    width: 10,
    height: 10,
    borderRadius: 5,
    backgroundColor: "#FFFFFF",
    borderWidth: 2,
    borderColor: "#E50914",
    marginLeft: -5,
  },
  scrubberThumbFullscreen: {
    width: 14,
    height: 14,
    borderRadius: 7,
    top: 2,
    marginLeft: -7,
  },
  scrubberThumbActive: {
    transform: [{ scale: 1.3 }],
  },
  scrubberPreviewBadge: {
    position: "absolute",
    top: -22,
    backgroundColor: "rgba(0, 0, 0, 0.88)",
    paddingHorizontal: 7,
    paddingVertical: 2,
    borderRadius: 5,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.2)",
    alignItems: "center",
  },
  scrubberPreviewText: {
    color: "#FFFFFF",
    fontSize: 10,
    fontWeight: "800",
  },
  timeRow: {
    flexDirection: "row",
    justifyContent: "space-between",
    alignItems: "center",
    marginTop: -2,
    marginBottom: 4,
  },
  timeTextFullscreen: {
    color: "#A3A3A3",
    fontSize: 12,
    fontWeight: "600",
  },
  bottomActionsRow: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-around",
    paddingTop: 4,
  },
  bottomActionItem: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    paddingVertical: 5,
    paddingHorizontal: 8,
  },
  bottomActionText: {
    color: "#E5E5E5",
    fontSize: 12,
    fontWeight: "600",
  },
  inlineBottomRow: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    marginTop: -2,
  },
  inlineTimeWrap: {
    flexDirection: "row",
    alignItems: "center",
    gap: 3,
  },
  inlineTimeText: {
    color: "#D4D4D4",
    fontSize: 10.5,
    fontWeight: "600",
  },
  inlineTimeDivider: {
    color: "#737373",
    fontSize: 10,
  },
  inlineActionsWrap: {
    flexDirection: "row",
    alignItems: "center",
    gap: 12,
  },
  inlineActionBtn: {
    padding: 3,
    alignItems: "center",
    justifyContent: "center",
  },
  inlineSpeedText: {
    color: "#FFFFFF",
    fontSize: 11,
    fontWeight: "800",
  },
  lockedContainer: {
    position: "absolute",
    top: 20,
    left: 0,
    right: 0,
    alignItems: "center",
    zIndex: 99,
  },
  unlockPill: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    backgroundColor: "rgba(20, 20, 24, 0.9)",
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.25)",
    paddingHorizontal: 12,
    paddingVertical: 5,
    borderRadius: 16,
  },
  unlockPillFullscreen: {
    paddingHorizontal: 16,
    paddingVertical: 8,
    borderRadius: 22,
    gap: 8,
  },
  unlockPillText: {
    color: "#FFFFFF",
    fontSize: 11.5,
    fontWeight: "700",
  },
  sheetBackdrop: {
    position: "absolute",
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
    backgroundColor: "rgba(0, 0, 0, 0.72)",
    zIndex: 999999,
    elevation: 999999,
    justifyContent: "center",
    alignItems: "center",
    padding: 12,
  },
  sheetBackdropFullscreen: {
    padding: 0,
    justifyContent: "flex-end",
    alignItems: "flex-end",
  },
  sheetCard: {
    width: "90%",
    maxHeight: "82%",
    backgroundColor: "#16161C",
    borderRadius: 14,
    borderWidth: 1,
    borderColor: "rgba(255, 255, 255, 0.15)",
    paddingHorizontal: 16,
    paddingTop: 12,
    paddingBottom: 14,
    shadowColor: "#000000",
    shadowOffset: { width: 0, height: 4 },
    shadowOpacity: 0.6,
    shadowRadius: 10,
    elevation: 10,
  },
  sheetCardLandscape: {
    position: "absolute",
    right: 0,
    top: 0,
    bottom: 0,
    width: 320,
    height: "100%",
    maxHeight: "100%",
    borderRadius: 0,
    borderTopLeftRadius: 16,
    borderBottomLeftRadius: 16,
    borderRightWidth: 0,
    paddingHorizontal: 18,
    paddingTop: 16,
    paddingBottom: 20,
  },
  sheetScroll: {
    maxHeight: 250,
  },
  sheetScrollLandscape: {
    maxHeight: "100%",
    flex: 1,
  },
  modalHeader: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    paddingBottom: 8,
    marginBottom: 6,
    borderBottomWidth: 1,
    borderBottomColor: "rgba(255, 255, 255, 0.08)",
  },
  modalHeaderTitleRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
  },
  modalTitle: {
    color: "#FFFFFF",
    fontSize: 14.5,
    fontWeight: "800",
  },
  optionsList: {
    gap: 4,
  },
  optionRow: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "space-between",
    paddingVertical: 12,
    paddingHorizontal: 12,
    borderRadius: 10,
  },
  optionRowSelected: {
    backgroundColor: "rgba(229, 9, 20, 0.14)",
  },
  optionLabel: {
    color: "#E5E5E5",
    fontSize: 13.5,
    fontWeight: "600",
  },
  channelRowInfo: {
    gap: 2,
  },
  bandwidthText: {
    color: "#737373",
    fontSize: 11,
    fontWeight: "500",
  },
});
