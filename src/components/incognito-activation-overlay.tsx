/* eslint-disable react-hooks/refs */
import { usePrivacy } from "@/context/privacy-context";
import { Ionicons } from "@expo/vector-icons";
import { BlurView } from "expo-blur";
import * as Haptics from "expo-haptics";
import { LinearGradient } from "expo-linear-gradient";
import { useCallback, useEffect, useRef } from "react";
import {
  Animated,
  Platform,
  Pressable,
  StyleSheet,
  Text,
  View,
} from "react-native";

export function IncognitoActivationOverlay() {
  const { incognitoEffect, dismissIncognitoEffect } = usePrivacy();

  // Animation values
  const overlayOpacity = useRef(new Animated.Value(0)).current;
  const iconScale = useRef(new Animated.Value(0.2)).current;
  const iconRotate = useRef(new Animated.Value(0)).current;
  const ring1Scale = useRef(new Animated.Value(0.4)).current;
  const ring1Opacity = useRef(new Animated.Value(0.9)).current;
  const ring2Scale = useRef(new Animated.Value(0.2)).current;
  const ring2Opacity = useRef(new Animated.Value(0.7)).current;
  const ring3Scale = useRef(new Animated.Value(0.1)).current;
  const ring3Opacity = useRef(new Animated.Value(0.85)).current;
  const textOpacity = useRef(new Animated.Value(0)).current;
  const textTranslateY = useRef(new Animated.Value(24)).current;

  const isExitingRef = useRef(false);

  const handleExit = useCallback(() => {
    if (isExitingRef.current) return;
    isExitingRef.current = true;

    Animated.parallel([
      Animated.timing(overlayOpacity, {
        toValue: 0,
        duration: 250,
        useNativeDriver: true,
      }),
      Animated.timing(iconScale, {
        toValue: 1.15,
        duration: 250,
        useNativeDriver: true,
      }),
    ]).start(() => {
      dismissIncognitoEffect();
      isExitingRef.current = false;
    });
  }, [overlayOpacity, iconScale, dismissIncognitoEffect]);

  const isActivate = incognitoEffect === "activate";

  // Visual configuration based on activation or deactivation
  const config = isActivate
    ? {
        ring1Color: "#C084FC",
        ring2Color: "#A855F7",
        ring3Color: "#F3E8FF",
        ambientColors: [
          "rgba(168, 85, 247, 0.32)",
          "rgba(88, 28, 135, 0.18)",
          "transparent",
        ] as const,
        emblemColors: ["#7E22CE", "#3B0764"] as const,
        emblemBorder: "rgba(192, 132, 252, 0.35)",
        emblemShadow: "#A855F7",
        iconName: "glasses" as const,
        iconSize: 54,
        pillBg: "rgba(168, 85, 247, 0.22)",
        pillBorder: "rgba(192, 132, 252, 0.5)",
        pillDot: "#34D399",
        pillText: "STEALTH MODE ACTIVATED",
        pillTextColor: "#E9D5FF",
        title: "CHẾ ĐỘ ẨN DANH",
        titleShadow: "rgba(168, 85, 247, 0.75)",
        subTitle: "Lịch sử xem & tìm kiếm đã được khóa bảo mật",
        subTitleColor: "#D8B4FE",
        feature1Icon: "shield-checkmark" as const,
        feature1Text: "Không lưu lịch sử",
        feature2Icon: "eye-off" as const,
        feature2Text: "Không lưu tiến độ",
        featureColor: "#C084FC",
        dotColor: "rgba(192, 132, 252, 0.5)",
        dismissTime: 1800,
      }
    : {
        ring1Color: "#34D399",
        ring2Color: "#059669",
        ring3Color: "#A7F3D0",
        ambientColors: [
          "rgba(16, 185, 129, 0.26)",
          "rgba(6, 78, 59, 0.18)",
          "transparent",
        ] as const,
        emblemColors: ["#059669", "#064E3B"] as const,
        emblemBorder: "rgba(52, 211, 153, 0.35)",
        emblemShadow: "#10B981",
        iconName: "eye" as const,
        iconSize: 50,
        pillBg: "rgba(16, 185, 129, 0.22)",
        pillBorder: "rgba(52, 211, 153, 0.5)",
        pillDot: "#60A5FA",
        pillText: "NORMAL MODE RESTORED",
        pillTextColor: "#D1FAE5",
        title: "ĐÃ TẮT ẨN DANH",
        titleShadow: "rgba(16, 185, 129, 0.75)",
        subTitle: "Lịch sử xem & tiến độ video đã được mở trở lại",
        subTitleColor: "#A7F3D0",
        feature1Icon: "time-outline" as const,
        feature1Text: "Đang lưu lịch sử",
        feature2Icon: "play-circle-outline" as const,
        feature2Text: "Ghi nhớ tiến độ",
        featureColor: "#34D399",
        dotColor: "rgba(52, 211, 153, 0.5)",
        dismissTime: 1600,
      };

  useEffect(() => {
    if (!incognitoEffect) {
      isExitingRef.current = false;
      return;
    }

    isExitingRef.current = false;

    // Reset values
    overlayOpacity.setValue(0);
    iconScale.setValue(0.2);
    iconRotate.setValue(0);
    ring1Scale.setValue(0.4);
    ring1Opacity.setValue(0.9);
    ring2Scale.setValue(0.2);
    ring2Opacity.setValue(0.7);
    ring3Scale.setValue(0.1);
    ring3Opacity.setValue(0.85);
    textOpacity.setValue(0);
    textTranslateY.setValue(24);

    // Initial haptic
    if (Platform.OS !== "web") {
      if (incognitoEffect === "activate") {
        Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Heavy).catch(() => {});
      } else {
        Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium).catch(() => {});
      }
    }

    // Sequence of animations
    Animated.parallel([
      Animated.timing(overlayOpacity, {
        toValue: 1,
        duration: 240,
        useNativeDriver: true,
      }),
      Animated.spring(iconScale, {
        toValue: 1,
        friction: 4.5,
        tension: 55,
        useNativeDriver: true,
      }),
      Animated.timing(iconRotate, {
        toValue: 1,
        duration: 380,
        useNativeDriver: true,
      }),
      Animated.parallel([
        Animated.timing(ring3Scale, {
          toValue: 1.8,
          duration: 700,
          useNativeDriver: true,
        }),
        Animated.timing(ring3Opacity, {
          toValue: 0,
          duration: 700,
          useNativeDriver: true,
        }),
      ]),
      Animated.parallel([
        Animated.timing(ring1Scale, {
          toValue: 2.5,
          duration: 900,
          useNativeDriver: true,
        }),
        Animated.timing(ring1Opacity, {
          toValue: 0,
          duration: 900,
          useNativeDriver: true,
        }),
      ]),
      Animated.sequence([
        Animated.delay(120),
        Animated.parallel([
          Animated.timing(ring2Scale, {
            toValue: 3.2,
            duration: 950,
            useNativeDriver: true,
          }),
          Animated.timing(ring2Opacity, {
            toValue: 0,
            duration: 950,
            useNativeDriver: true,
          }),
        ]),
      ]),
      Animated.sequence([
        Animated.delay(180),
        Animated.parallel([
          Animated.timing(textOpacity, {
            toValue: 1,
            duration: 350,
            useNativeDriver: true,
          }),
          Animated.spring(textTranslateY, {
            toValue: 0,
            friction: 6,
            tension: 40,
            useNativeDriver: true,
          }),
        ]),
      ]),
    ]).start();

    // Secondary haptic
    const hapticTimer = setTimeout(() => {
      if (Platform.OS !== "web") {
        Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(
          () => {}
        );
      }
    }, 320);

    // Auto-dismiss timer
    const exitTimer = setTimeout(() => {
      handleExit();
    }, config.dismissTime);

    return () => {
      clearTimeout(hapticTimer);
      clearTimeout(exitTimer);
    };
  }, [
    incognitoEffect,
    handleExit,
    config.dismissTime,
    overlayOpacity,
    iconScale,
    iconRotate,
    ring1Scale,
    ring1Opacity,
    ring2Scale,
    ring2Opacity,
    ring3Scale,
    ring3Opacity,
    textOpacity,
    textTranslateY,
  ]);

  if (!incognitoEffect) return null;

  const spin = iconRotate.interpolate({
    inputRange: [0, 1],
    outputRange: ["-12deg", "0deg"],
  });

  return (
    <Animated.View
      style={[
        styles.overlay,
        {
          opacity: overlayOpacity,
        },
      ]}
    >
      <Pressable style={StyleSheet.absoluteFill} onPress={handleExit}>
        {Platform.OS !== "web" ? (
          <BlurView
            intensity={95}
            tint="dark"
            style={StyleSheet.absoluteFill}
          />
        ) : (
          <View
            style={[
              StyleSheet.absoluteFill,
              { backgroundColor: "rgba(10, 4, 24, 0.96)" },
            ]}
          />
        )}

        {/* Ambient Dark Glow */}
        <LinearGradient
          colors={config.ambientColors}
          style={styles.ambientGlow}
          start={{ x: 0.5, y: 0.2 }}
          end={{ x: 0.5, y: 0.8 }}
        />

        <View style={styles.centerContainer}>
          {/* Shockwave Pulse Ring 2 (Outer) */}
          <Animated.View
            style={[
              styles.pulseRing,
              {
                transform: [{ scale: ring2Scale }],
                opacity: ring2Opacity,
                borderColor: config.ring2Color,
              },
            ]}
          />

          {/* Shockwave Pulse Ring 1 (Mid) */}
          <Animated.View
            style={[
              styles.pulseRing,
              {
                transform: [{ scale: ring1Scale }],
                opacity: ring1Opacity,
                borderColor: config.ring1Color,
              },
            ]}
          />

          {/* Shockwave Pulse Ring 3 (Inner Highlight) */}
          <Animated.View
            style={[
              styles.pulseRing,
              {
                transform: [{ scale: ring3Scale }],
                opacity: ring3Opacity,
                borderColor: config.ring3Color,
              },
            ]}
          />

          {/* Center Emblem Shield */}
          <Animated.View
            style={[
              styles.emblemWrapper,
              {
                backgroundColor: config.emblemBorder,
                shadowColor: config.emblemShadow,
                transform: [{ scale: iconScale }, { rotate: spin }],
              },
            ]}
          >
            <LinearGradient
              colors={config.emblemColors}
              start={{ x: 0, y: 0 }}
              end={{ x: 1, y: 1 }}
              style={styles.emblemGradient}
            >
              <Ionicons
                name={config.iconName}
                size={config.iconSize}
                color="#FFFFFF"
              />
            </LinearGradient>
          </Animated.View>

          {/* Cinematic Text Block */}
          <Animated.View
            style={[
              styles.textContainer,
              {
                opacity: textOpacity,
                transform: [{ translateY: textTranslateY }],
              },
            ]}
          >
            <View
              style={[
                styles.stealthPill,
                {
                  backgroundColor: config.pillBg,
                  borderColor: config.pillBorder,
                },
              ]}
            >
              <View
                style={[styles.stealthDot, { backgroundColor: config.pillDot }]}
              />
              <Text
                style={[
                  styles.stealthPillText,
                  { color: config.pillTextColor },
                ]}
              >
                {config.pillText}
              </Text>
            </View>

            <Text
              style={[
                styles.mainTitle,
                { textShadowColor: config.titleShadow },
              ]}
            >
              {config.title}
            </Text>

            <Text style={[styles.subTitle, { color: config.subTitleColor }]}>
              {config.subTitle}
            </Text>

            <View style={styles.featureRow}>
              <View style={styles.featureItem}>
                <Ionicons
                  name={config.feature1Icon}
                  size={13}
                  color={config.featureColor}
                />
                <Text
                  style={[styles.featureText, { color: config.featureColor }]}
                >
                  {config.feature1Text}
                </Text>
              </View>
              <Text style={[styles.dotSeparator, { color: config.dotColor }]}>
                •
              </Text>
              <View style={styles.featureItem}>
                <Ionicons
                  name={config.feature2Icon}
                  size={13}
                  color={config.featureColor}
                />
                <Text
                  style={[styles.featureText, { color: config.featureColor }]}
                >
                  {config.feature2Text}
                </Text>
              </View>
            </View>
          </Animated.View>
        </View>

        <Text style={styles.tapToDismiss}>Chạm vào màn hình để tiếp tục</Text>
      </Pressable>
    </Animated.View>
  );
}

const styles = StyleSheet.create({
  overlay: {
    position: "absolute",
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
    zIndex: 999999,
    elevation: 9999,
    backgroundColor: "rgba(8, 3, 18, 0.92)",
  },
  ambientGlow: {
    position: "absolute",
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
  },
  centerContainer: {
    flex: 1,
    justifyContent: "center",
    alignItems: "center",
    paddingHorizontal: 24,
  },
  pulseRing: {
    position: "absolute",
    width: 140,
    height: 140,
    borderRadius: 70,
    borderWidth: 2,
  },
  emblemWrapper: {
    width: 110,
    height: 110,
    borderRadius: 55,
    padding: 3,
    shadowOffset: { width: 0, height: 6 },
    shadowOpacity: 0.8,
    shadowRadius: 28,
    elevation: 12,
    marginBottom: 26,
  },
  emblemGradient: {
    flex: 1,
    borderRadius: 52,
    alignItems: "center",
    justifyContent: "center",
    borderWidth: 1.5,
    borderColor: "rgba(255, 255, 255, 0.35)",
  },
  textContainer: {
    alignItems: "center",
    gap: 8,
  },
  stealthPill: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    paddingHorizontal: 12,
    paddingVertical: 5,
    borderRadius: 14,
    borderWidth: 1,
    marginBottom: 4,
  },
  stealthDot: {
    width: 6,
    height: 6,
    borderRadius: 3,
  },
  stealthPillText: {
    fontSize: 10.5,
    fontWeight: "800",
    letterSpacing: 1.2,
  },
  mainTitle: {
    color: "#FFFFFF",
    fontSize: 28,
    fontWeight: "900",
    letterSpacing: -0.5,
    textShadowOffset: { width: 0, height: 2 },
    textShadowRadius: 16,
  },
  subTitle: {
    fontSize: 13,
    textAlign: "center",
    fontWeight: "500",
    marginTop: 2,
  },
  featureRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
    marginTop: 10,
  },
  featureItem: {
    flexDirection: "row",
    alignItems: "center",
    gap: 5,
  },
  featureText: {
    fontSize: 12,
    fontWeight: "600",
  },
  dotSeparator: {
    fontSize: 12,
  },
  tapToDismiss: {
    position: "absolute",
    bottom: 38,
    alignSelf: "center",
    color: "rgba(255, 255, 255, 0.35)",
    fontSize: 11.5,
    fontWeight: "500",
    letterSpacing: 0.3,
  },
});
