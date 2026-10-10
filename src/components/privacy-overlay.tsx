import React from 'react';
import { StyleSheet, View, Text, Platform } from 'react-native';
import { BlurView } from 'expo-blur';
import { Ionicons } from '@expo/vector-icons';
import { useAppTheme } from '@/context/theme-context';
import { usePrivacy } from '@/context/privacy-context';

export function PrivacyOverlay() {
  const { colors, isDark } = useAppTheme();
  const { isOverlayVisible } = usePrivacy();

  if (!isOverlayVisible) {
    return null;
  }

  return (
    <View
      style={[
        styles.container,
        {
          backgroundColor: isDark ? '#08090C' : '#FFFFFF',
        },
      ]}
      pointerEvents="auto"
    >
      {Platform.OS !== 'web' ? (
        <BlurView
          intensity={95}
          tint={isDark ? 'dark' : 'light'}
          style={StyleSheet.absoluteFill}
        />
      ) : null}

      <View style={styles.card}>
        <View
          style={[
            styles.shieldCircle,
            {
              backgroundColor: colors.primaryAlpha,
              borderColor: colors.primary,
            },
          ]}
        >
          <Ionicons name="shield-checkmark" size={38} color={colors.primary} />
        </View>

        <Text style={[styles.brandTitle, { color: colors.text }]}>
          hz<Text style={{ color: colors.primary }}>tv</Text>
          <Text style={{ color: colors.primary }}>+</Text>
        </Text>

        <View
          style={[
            styles.privacyBadge,
            {
              backgroundColor: isDark
                ? 'rgba(255, 255, 255, 0.06)'
                : 'rgba(0, 0, 0, 0.05)',
              borderColor: colors.cardBorder,
            },
          ]}
        >
          <Ionicons name="lock-closed" size={11} color={colors.primary} />
          <Text style={[styles.privacyBadgeText, { color: colors.textSecondary }]}>
            BẢO MẬT ĐA NHIỆM
          </Text>
        </View>

        <Text style={[styles.subText, { color: colors.textMuted }]}>
          Nội dung đã được che chắn để bảo vệ quyền riêng tư
        </Text>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    bottom: 0,
    zIndex: 999999,
    elevation: 9999,
    justifyContent: 'center',
    alignItems: 'center',
  },
  card: {
    alignItems: 'center',
    gap: 10,
    paddingHorizontal: 28,
  },
  shieldCircle: {
    width: 76,
    height: 76,
    borderRadius: 38,
    borderWidth: 1.5,
    justifyContent: 'center',
    alignItems: 'center',
    marginBottom: 6,
  },
  brandTitle: {
    fontSize: 26,
    fontWeight: '900',
    letterSpacing: -0.5,
  },
  privacyBadge: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 5,
    paddingHorizontal: 12,
    paddingVertical: 5,
    borderRadius: 12,
    borderWidth: 1,
    marginTop: 2,
  },
  privacyBadgeText: {
    fontSize: 11,
    fontWeight: '700',
    letterSpacing: 0.5,
  },
  subText: {
    fontSize: 12,
    textAlign: 'center',
    marginTop: 4,
    maxWidth: 240,
    lineHeight: 17,
  },
});
