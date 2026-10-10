import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  ActivityIndicator,
  Alert,
  KeyboardAvoidingView,
  Platform,
  ScrollView,
  StyleSheet,
  Switch,
  Text,
  TextInput,
  TouchableOpacity,
  View,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Ionicons, MaterialIcons } from '@expo/vector-icons';
import * as Haptics from 'expo-haptics';
import {
  checkDomain,
  DEFAULT_BASE,
  DetectedDomain,
  javhdz,
  smartAutoDetectDomain,
} from '@/services/javhdz';
import { StorageService } from '@/services/storage';
import {
  ACCENT_COLORS,
  ThemeMode,
  useAppTheme,
} from '@/context/theme-context';
import { usePrivacy } from '@/context/privacy-context';

// Các đuôi tên miền gợi ý nhanh
const SUGGESTED_EXTENSIONS = ['la', 'net', 'vip', 'com', 'today', 'tv'];

export default function SettingsScreen() {
  const insets = useSafeAreaInsets();
  const { themeMode, setThemeMode, accentColor, setAccentColor, colors, isDark } = useAppTheme();
  const { privacyProtection, setPrivacyProtection, isIncognito, setIncognito } = usePrivacy();

  const [currentBaseUrl, setCurrentBaseUrl] = useState<string>(javhdz.getBaseUrl());

  // Trích xuất đuôi hiện tại (vd: "https://javhdz.la" -> "la")
  const initialExt = useMemo(() => {
    const match = javhdz.getBaseUrl().match(/javhdz\.([a-z0-9]+)/i);
    return match ? match[1] : 'la';
  }, []);

  const [extensionInput, setExtensionInput] = useState<string>(initialExt);
  const [isChecking, setIsChecking] = useState<boolean>(true);
  const [isAutoDetecting, setIsAutoDetecting] = useState<boolean>(false);
  const [detectedList, setDetectedList] = useState<DetectedDomain[]>([]);
  const [pingResult, setPingResult] = useState<{
    latency: number | null;
    success: boolean | null;
    error?: string;
  }>({
    latency: null,
    success: null,
  });

  const testConnection = useCallback(async (urlToTest: string) => {
    setIsChecking(true);
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light).catch(() => {});
    const result = await checkDomain(urlToTest);
    setIsChecking(false);
    if (result.success) {
      setPingResult({
        latency: result.latencyMs,
        success: true,
      });
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
    } else {
      setPingResult({
        latency: result.latencyMs,
        success: false,
        error: result.error,
      });
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Error).catch(() => {});
    }
  }, []);

  useEffect(() => {
    let isMounted = true;
    checkDomain(javhdz.getBaseUrl()).then((result) => {
      if (!isMounted) return;
      if (result.success) {
        setPingResult({ latency: result.latencyMs, success: true });
      } else {
        setPingResult({ latency: result.latencyMs, success: false, error: result.error });
      }
      setIsChecking(false);
    });

    return () => {
      isMounted = false;
    };
  }, []);

  // Xử lý chuyển đổi Theme Mode
  const handleChangeThemeMode = (mode: ThemeMode) => {
    Haptics.selectionAsync().catch(() => {});
    setThemeMode(mode);
  };

  // Xử lý đổi Accent Color
  const handleChangeAccentColor = (hex: string) => {
    Haptics.selectionAsync().catch(() => {});
    setAccentColor(hex);
  };

  // Xử lý tự động dò tìm qua Google / Bing
  const handleAutoDetect = async () => {
    setIsAutoDetecting(true);
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium).catch(() => {});
    try {
      const { best, allWorking, error } = await smartAutoDetectDomain();
      setIsAutoDetecting(false);
      if (best) {
        setDetectedList(allWorking);
        javhdz.setBaseUrl(best.url);
        setCurrentBaseUrl(best.url);
        setExtensionInput(best.extension);
        await StorageService.setCustomDomain(best.url);
        setPingResult({ latency: best.latencyMs, success: true });
        Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
        Alert.alert(
          'Đã tìm thấy tên miền tối ưu!',
          `Đã tra cứu Google & Bing và kết nối thành công:\n${best.url}\nĐộ trễ: ${best.latencyMs}ms (${
            best.source === 'search' ? 'Tìm thấy từ kết quả tìm kiếm' : 'Máy chủ phản hồi nhanh nhất'
          })`
        );
      } else {
        Haptics.notificationAsync(Haptics.NotificationFeedbackType.Error).catch(() => {});
        Alert.alert('Không tìm thấy', error || 'Không thể kết nối đến máy chủ nào lúc này.');
      }
    } catch (e: unknown) {
      setIsAutoDetecting(false);
      const msg = e instanceof Error ? e.message : 'Lỗi khi dò tìm';
      Alert.alert('Lỗi', msg);
    }
  };

  // Xử lý áp dụng đuôi tên miền mới
  const handleApplyExtension = async (extOverride?: string) => {
    const rawExt = (extOverride !== undefined ? extOverride : extensionInput).trim();
    const cleanExt = rawExt.replace(/^[./]+/, '').toLowerCase();

    if (!cleanExt) {
      Alert.alert('Thông báo', 'Vui lòng nhập đuôi tên miền (ví dụ: la, net, vip)');
      return;
    }

    const newFullDomain = `https://javhdz.${cleanExt}`;

    setIsChecking(true);
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light).catch(() => {});
    const result = await checkDomain(newFullDomain);
    setIsChecking(false);

    if (result.success) {
      javhdz.setBaseUrl(newFullDomain);
      setCurrentBaseUrl(newFullDomain);
      setExtensionInput(cleanExt);
      await StorageService.setCustomDomain(newFullDomain);
      setPingResult({ latency: result.latencyMs, success: true });
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
      Alert.alert(
        'Đổi thành công',
        `Đã kích hoạt tên miền:\n${newFullDomain}\nĐộ trễ phản hồi: ${result.latencyMs}ms`
      );
    } else {
      Alert.alert(
        'Cảnh báo kết nối',
        `Không thể kết nối đến ${newFullDomain} (${result.error || 'Timeout'}).\nBạn có muốn vẫn lưu tên miền này không?`,
        [
          { text: 'Hủy', style: 'cancel' },
          {
            text: 'Vẫn lưu',
            style: 'destructive',
            onPress: async () => {
              javhdz.setBaseUrl(newFullDomain);
              setCurrentBaseUrl(newFullDomain);
              setExtensionInput(cleanExt);
              await StorageService.setCustomDomain(newFullDomain);
              setPingResult({ latency: null, success: false, error: result.error });
            },
          },
        ]
      );
    }
  };

  const handleResetDefault = async () => {
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium).catch(() => {});
    javhdz.setBaseUrl(DEFAULT_BASE);
    setCurrentBaseUrl(DEFAULT_BASE);
    setExtensionInput('la');
    await StorageService.resetCustomDomain();
    testConnection(DEFAULT_BASE);
    Alert.alert('Hoàn tất', `Đã khôi phục về tên miền mặc định:\n${DEFAULT_BASE}`);
  };

  const handleClearHistory = () => {
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Warning).catch(() => {});
    Alert.alert('Xác nhận', 'Bạn có chắc chắn muốn xóa toàn bộ lịch sử xem không?', [
      { text: 'Hủy', style: 'cancel' },
      {
        text: 'Xóa ngay',
        style: 'destructive',
        onPress: async () => {
          await StorageService.clearHistory();
          Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
          Alert.alert('Thành công', 'Đã xóa toàn bộ lịch sử xem');
        },
      },
    ]);
  };

  const handleClearFavorites = () => {
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Warning).catch(() => {});
    Alert.alert('Xác nhận', 'Bạn có chắc chắn muốn xóa tất cả phim trong danh sách yêu thích?', [
      { text: 'Hủy', style: 'cancel' },
      {
        text: 'Xóa tất cả',
        style: 'destructive',
        onPress: async () => {
          await StorageService.clearFavorites();
          Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
          Alert.alert('Thành công', 'Đã xóa danh sách yêu thích');
        },
      },
    ]);
  };

  return (
    <KeyboardAvoidingView
      behavior={Platform.OS === 'ios' ? 'padding' : undefined}
      style={[styles.container, { backgroundColor: colors.background }]}>
      <ScrollView
        contentContainerStyle={[
          styles.scrollContent,
          { paddingTop: insets.top + 10, paddingBottom: insets.bottom + 80 },
        ]}
        showsVerticalScrollIndicator={false}>
        {/* Header Apple TV Title */}
        <View style={styles.header}>
          <View
            style={[
              styles.badge,
              { backgroundColor: colors.primaryAlpha, borderColor: colors.primary },
            ]}>
            <Ionicons name="settings-sharp" size={13} color={colors.primary} />
            <Text style={[styles.badgeText, { color: colors.primary }]}>HỆ THỐNG & GIAO DIỆN</Text>
          </View>
          <Text style={[styles.title, { color: colors.text }]}>Cài đặt</Text>
          <Text style={[styles.subtitle, { color: colors.textSecondary }]}>
            Tùy biến chủ đề hiển thị, màu sắc nhấn và cấu hình tên miền máy chủ.
          </Text>
        </View>

        {/* SECTION 1: THEME & APPEARANCE */}
        <Text style={[styles.sectionTitle, { color: colors.textSecondary }]}>
          GIAO DIỆN & CHỦ ĐỀ
        </Text>
        <View
          style={[
            styles.cardGroup,
            { backgroundColor: colors.card, borderColor: colors.cardBorder },
          ]}>
          <Text style={[styles.groupSubtitle, { color: colors.textMuted }]}>
            CHẾ ĐỘ HIỂN THỊ
          </Text>
          <View style={styles.themeModeGrid}>
            {/* Dark Mode Option */}
            <TouchableOpacity
              style={[
                styles.themeModeCard,
                { backgroundColor: isDark ? 'rgba(255, 255, 255, 0.05)' : 'rgba(0, 0, 0, 0.03)' },
                themeMode === 'dark' && {
                  borderColor: colors.primary,
                  backgroundColor: colors.primaryAlpha,
                },
              ]}
              onPress={() => handleChangeThemeMode('dark')}
              activeOpacity={0.7}>
              <View
                style={[
                  styles.themeIconCircle,
                  themeMode === 'dark' && { backgroundColor: colors.primary },
                ]}>
                <Ionicons
                  name="moon"
                  size={16}
                  color={themeMode === 'dark' ? '#FFFFFF' : colors.textSecondary}
                />
              </View>
              <Text
                style={[
                  styles.themeModeLabel,
                  { color: colors.text },
                  themeMode === 'dark' && { color: colors.primary, fontWeight: '700' },
                ]}>
                Tối (Dark)
              </Text>
              <Text style={[styles.themeModeDesc, { color: colors.textMuted }]}>OLED tiết kiệm pin</Text>
            </TouchableOpacity>

            {/* Light Mode Option */}
            <TouchableOpacity
              style={[
                styles.themeModeCard,
                { backgroundColor: isDark ? 'rgba(255, 255, 255, 0.05)' : 'rgba(0, 0, 0, 0.03)' },
                themeMode === 'light' && {
                  borderColor: colors.primary,
                  backgroundColor: colors.primaryAlpha,
                },
              ]}
              onPress={() => handleChangeThemeMode('light')}
              activeOpacity={0.7}>
              <View
                style={[
                  styles.themeIconCircle,
                  themeMode === 'light' && { backgroundColor: colors.primary },
                ]}>
                <Ionicons
                  name="sunny"
                  size={16}
                  color={themeMode === 'light' ? '#FFFFFF' : colors.textSecondary}
                />
              </View>
              <Text
                style={[
                  styles.themeModeLabel,
                  { color: colors.text },
                  themeMode === 'light' && { color: colors.primary, fontWeight: '700' },
                ]}>
                Sáng (Light)
              </Text>
              <Text style={[styles.themeModeDesc, { color: colors.textMuted }]}>Độ sáng cao</Text>
            </TouchableOpacity>

            {/* System Option */}
            <TouchableOpacity
              style={[
                styles.themeModeCard,
                { backgroundColor: isDark ? 'rgba(255, 255, 255, 0.05)' : 'rgba(0, 0, 0, 0.03)' },
                themeMode === 'system' && {
                  borderColor: colors.primary,
                  backgroundColor: colors.primaryAlpha,
                },
              ]}
              onPress={() => handleChangeThemeMode('system')}
              activeOpacity={0.7}>
              <View
                style={[
                  styles.themeIconCircle,
                  themeMode === 'system' && { backgroundColor: colors.primary },
                ]}>
                <Ionicons
                  name="phone-portrait-outline"
                  size={16}
                  color={themeMode === 'system' ? '#FFFFFF' : colors.textSecondary}
                />
              </View>
              <Text
                style={[
                  styles.themeModeLabel,
                  { color: colors.text },
                  themeMode === 'system' && { color: colors.primary, fontWeight: '700' },
                ]}>
                Hệ thống
              </Text>
              <Text style={[styles.themeModeDesc, { color: colors.textMuted }]}>Theo thiết bị</Text>
            </TouchableOpacity>
          </View>

          {/* Accent Color Palette */}
          <View style={styles.accentSectionDivider}>
            <Text style={[styles.groupSubtitle, { color: colors.textMuted, marginBottom: 12 }]}>
              MÀU NHẤN CHỦ ĐẠO
            </Text>
            <View style={styles.accentColorsRow}>
              {ACCENT_COLORS.map((accent) => {
                const isSelected = accentColor.toLowerCase() === accent.hex.toLowerCase();
                return (
                  <TouchableOpacity
                    key={accent.id}
                    style={styles.accentItem}
                    onPress={() => handleChangeAccentColor(accent.hex)}
                    activeOpacity={0.8}>
                    <View
                      style={[
                        styles.accentCircle,
                        {
                          backgroundColor: accent.hex,
                          shadowColor: accent.hex,
                          shadowOpacity: isSelected ? 0.75 : 0.4,
                          shadowRadius: isSelected ? 8 : 4,
                          elevation: isSelected ? 6 : 3,
                        },
                        isSelected && [
                          styles.accentCircleSelected,
                          { borderColor: isDark ? '#FFFFFF' : '#12141A' },
                        ],
                      ]}>
                      {isSelected && (
                        <Ionicons name="checkmark" size={14} color="#FFFFFF" />
                      )}
                    </View>
                    <Text
                      style={[
                        styles.accentName,
                        { color: colors.textSecondary },
                        isSelected && { color: colors.text, fontWeight: '700' },
                      ]}
                      numberOfLines={1}>
                      {accent.name}
                    </Text>
                  </TouchableOpacity>
                );
              })}
            </View>
          </View>
        </View>

        {/* SECTION: PRIVACY & SECURITY */}
        <Text style={[styles.sectionTitle, { color: colors.textSecondary }]}>
          BẢO MẬT & QUYỀN RIÊNG TƯ
        </Text>
        <View
          style={[
            styles.cardGroup,
            { backgroundColor: colors.card, borderColor: colors.cardBorder },
          ]}>
          <View style={styles.settingRow}>
            <View style={styles.settingRowLeft}>
              <View
                style={[
                  styles.settingIconBox,
                  { backgroundColor: colors.primaryAlpha },
                ]}>
                <Ionicons name="shield-checkmark" size={18} color={colors.primary} />
              </View>
              <View style={{ flex: 1, paddingRight: 10 }}>
                <Text style={[styles.settingRowTitle, { color: colors.text }]}>
                  Bảo vệ màn hình đa nhiệm
                </Text>
                <Text style={[styles.settingRowDesc, { color: colors.textSecondary }]}>
                  Tự động che mờ khi vuốt chuyển ứng dụng (App Switcher)
                </Text>
              </View>
            </View>
            <Switch
              value={privacyProtection}
              onValueChange={async (val) => {
                if (Platform.OS !== 'web') {
                  Haptics.selectionAsync().catch(() => {});
                }
                await setPrivacyProtection(val);
              }}
              trackColor={{ false: colors.cardBorder, true: colors.primary }}
              thumbColor={Platform.OS === 'ios' ? undefined : (privacyProtection ? '#FFFFFF' : '#F4F3F4')}
            />
          </View>

          <View style={[styles.rowDivider, { borderTopColor: colors.border }]} />

          <View style={styles.settingRow}>
            <View style={styles.settingRowLeft}>
              <View
                style={[
                  styles.settingIconBox,
                  { backgroundColor: isIncognito ? 'rgba(168, 85, 247, 0.2)' : colors.primaryAlpha },
                ]}>
                <Ionicons
                  name={isIncognito ? "glasses" : "glasses-outline"}
                  size={18}
                  color={isIncognito ? "#A855F7" : colors.primary}
                />
              </View>
              <View style={{ flex: 1, paddingRight: 10 }}>
                <Text style={[styles.settingRowTitle, { color: colors.text }]}>
                  Chế độ ẩn danh (Incognito)
                </Text>
                <Text style={[styles.settingRowDesc, { color: colors.textSecondary }]}>
                  Không lưu lịch sử xem, tiến độ video và từ khóa tìm kiếm
                </Text>
              </View>
            </View>
            <Switch
              value={isIncognito}
              onValueChange={async (val) => {
                if (Platform.OS !== 'web') {
                  Haptics.selectionAsync().catch(() => {});
                }
                await setIncognito(val);
              }}
              trackColor={{ false: colors.cardBorder, true: '#A855F7' }}
              thumbColor={Platform.OS === 'ios' ? undefined : (isIncognito ? '#FFFFFF' : '#F4F3F4')}
            />
          </View>
        </View>

        {/* SECTION 2: SERVER & DOMAIN STATUS */}
        <Text style={[styles.sectionTitle, { color: colors.textSecondary }]}>
          MÁY CHỦ & TÊN MIỀN
        </Text>
        <View
          style={[
            styles.card,
            { backgroundColor: colors.card, borderColor: colors.cardBorder },
          ]}>
          <View style={styles.cardHeader}>
            <View
              style={[
                styles.cardIconBox,
                { backgroundColor: colors.primaryAlpha },
              ]}>
              <MaterialIcons name="dns" size={20} color={colors.primary} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={[styles.cardLabel, { color: colors.textSecondary }]}>
                TÊN MIỀN ĐANG KÍCH HOẠT
              </Text>
              <Text style={[styles.activeUrlText, { color: colors.text }]} numberOfLines={1}>
                {currentBaseUrl}
              </Text>
            </View>
          </View>

          <View
            style={[
              styles.statusRow,
              { borderTopColor: colors.border },
            ]}>
            <View style={styles.statusIndicator}>
              <View
                style={[
                  styles.statusDot,
                  pingResult.success === true
                    ? styles.statusDotGreen
                    : pingResult.success === false
                    ? styles.statusDotRed
                    : styles.statusDotGray,
                ]}
              />
              <Text style={[styles.statusText, { color: colors.textSecondary }]}>
                {isChecking
                  ? 'Đang kiểm tra kết nối...'
                  : pingResult.success === true
                  ? `Hoạt động tốt (${pingResult.latency}ms)`
                  : pingResult.success === false
                  ? `Mất kết nối (${pingResult.error || 'Lỗi'})`
                  : 'Chưa kiểm tra'}
              </Text>
            </View>

            <TouchableOpacity
              style={[
                styles.pingButton,
                { backgroundColor: isDark ? 'rgba(255, 255, 255, 0.1)' : 'rgba(0, 0, 0, 0.06)' },
                isChecking && { opacity: 0.6 },
              ]}
              onPress={() => testConnection(currentBaseUrl)}
              disabled={isChecking}
              activeOpacity={0.7}>
              {isChecking ? (
                <ActivityIndicator size="small" color={colors.text} />
              ) : (
                <>
                  <Ionicons name="refresh-outline" size={14} color={colors.text} />
                  <Text style={[styles.pingButtonText, { color: colors.text }]}>Kiểm tra</Text>
                </>
              )}
            </TouchableOpacity>
          </View>
        </View>

        {/* SECTION 3: SMART AUTO-DETECT */}
        <Text style={[styles.sectionTitle, { color: colors.textSecondary }]}>
          TỰ ĐỘNG DÒ TÌM THÔNG MINH
        </Text>
        <View
          style={[
            styles.cardGroup,
            { backgroundColor: colors.card, borderColor: colors.cardBorder },
          ]}>
          <View style={styles.autoDetectHeader}>
            <View
              style={[
                styles.radarIconBox,
                { backgroundColor: colors.primaryAlpha },
              ]}>
              <Ionicons name="sparkles" size={20} color={colors.primary} />
            </View>
            <View style={{ flex: 1 }}>
              <Text style={[styles.autoDetectTitle, { color: colors.text }]}>
                Dò tìm qua Google & Bing
              </Text>
              <Text style={[styles.autoDetectDesc, { color: colors.textSecondary }]}>
                Tìm từ khóa &quot;javhdz&quot; trên công cụ tìm kiếm và tự động chọn máy chủ hoạt động nhanh nhất.
              </Text>
            </View>
          </View>

          <TouchableOpacity
            style={[
              styles.autoDetectBtn,
              { backgroundColor: colors.primary },
              isAutoDetecting && { opacity: 0.7 },
            ]}
            onPress={handleAutoDetect}
            disabled={isAutoDetecting}
            activeOpacity={0.8}>
            {isAutoDetecting ? (
              <>
                <ActivityIndicator size="small" color="#FFFFFF" style={{ marginRight: 8 }} />
                <Text style={styles.autoDetectBtnText}>Đang tra cứu & đo tốc độ máy chủ...</Text>
              </>
            ) : (
              <>
                <Ionicons name="search" size={16} color="#FFFFFF" style={{ marginRight: 6 }} />
                <Text style={styles.autoDetectBtnText}>Tìm & Kết nối tự động</Text>
              </>
            )}
          </TouchableOpacity>

          {detectedList.length > 0 && (
            <View style={[styles.discoveredContainer, { borderTopColor: colors.border }]}>
              <Text style={[styles.discoveredLabel, { color: colors.textSecondary }]}>
                Máy chủ đang online ({detectedList.length}):
              </Text>
              <View style={styles.discoveredRow}>
                {detectedList.map((item) => {
                  const isActive = currentBaseUrl.toLowerCase() === item.url.toLowerCase();
                  return (
                    <TouchableOpacity
                      key={item.url}
                      style={[
                        styles.discoveredPill,
                        {
                          backgroundColor: isDark
                            ? 'rgba(255, 255, 255, 0.06)'
                            : 'rgba(0, 0, 0, 0.04)',
                          borderColor: colors.cardBorder,
                        },
                        isActive && {
                          borderColor: colors.primary,
                          backgroundColor: colors.primaryAlpha,
                        },
                      ]}
                      onPress={() => {
                        Haptics.selectionAsync().catch(() => {});
                        javhdz.setBaseUrl(item.url);
                        setCurrentBaseUrl(item.url);
                        setExtensionInput(item.extension);
                        StorageService.setCustomDomain(item.url);
                        testConnection(item.url);
                      }}
                      activeOpacity={0.7}>
                      <View
                        style={[
                          styles.miniDot,
                          { backgroundColor: item.latencyMs < 1000 ? '#30D158' : '#FFD60A' },
                        ]}
                      />
                      <Text
                        style={[
                          styles.discoveredText,
                          { color: colors.textSecondary },
                          isActive && { color: colors.primary, fontWeight: '700' },
                        ]}>
                        .{item.extension} ({item.latencyMs}ms)
                      </Text>
                    </TouchableOpacity>
                  );
                })}
              </View>
            </View>
          )}
        </View>

        {/* SECTION 4: MANUAL SUFFIX EXTENSION INPUT */}
        <Text style={[styles.sectionTitle, { color: colors.textSecondary }]}>
          ĐỔI ĐUÔI THỦ CÔNG
        </Text>
        <View
          style={[
            styles.cardGroup,
            { backgroundColor: colors.card, borderColor: colors.cardBorder },
          ]}>
          <Text style={[styles.inputInstruction, { color: colors.textSecondary }]}>
            Định dạng:{' '}
            <Text style={{ color: colors.primary, fontWeight: '700' }}>https://javhdz.</Text> + [đuôi]
          </Text>

          <View
            style={[
              styles.domainInputRow,
              {
                backgroundColor: isDark ? 'rgba(0, 0, 0, 0.35)' : 'rgba(0, 0, 0, 0.04)',
                borderColor: colors.cardBorder,
              },
            ]}>
            <View
              style={[
                styles.prefixBadge,
                { backgroundColor: colors.primaryAlpha, borderRightColor: colors.cardBorder },
              ]}>
              <Text style={[styles.prefixText, { color: colors.primary }]}>javhdz.</Text>
            </View>

            <TextInput
              style={[styles.extensionInput, { color: colors.text }]}
              value={extensionInput}
              onChangeText={(text) => setExtensionInput(text.replace(/^[./]+/, '').toLowerCase())}
              placeholder="ví dụ: la, net, vip"
              placeholderTextColor={colors.textMuted}
              autoCapitalize="none"
              autoCorrect={false}
              keyboardType="url"
            />
          </View>

          {/* Quick chips for common extensions */}
          <View style={styles.chipsContainer}>
            <Text style={[styles.chipsLabel, { color: colors.textMuted }]}>Gợi ý nhanh:</Text>
            <View style={styles.chipsList}>
              {SUGGESTED_EXTENSIONS.map((ext) => {
                const isActive = extensionInput.toLowerCase() === ext;
                return (
                  <TouchableOpacity
                    key={ext}
                    style={[
                      styles.chip,
                      {
                        backgroundColor: isDark
                          ? 'rgba(255, 255, 255, 0.06)'
                          : 'rgba(0, 0, 0, 0.04)',
                        borderColor: colors.cardBorder,
                      },
                      isActive && {
                        backgroundColor: colors.primaryAlpha,
                        borderColor: colors.primary,
                      },
                    ]}
                    onPress={() => {
                      Haptics.selectionAsync().catch(() => {});
                      setExtensionInput(ext);
                      handleApplyExtension(ext);
                    }}
                    activeOpacity={0.7}>
                    <Text
                      style={[
                        styles.chipText,
                        { color: colors.textSecondary },
                        isActive && { color: colors.primary, fontWeight: '700' },
                      ]}>
                      .{ext}
                    </Text>
                  </TouchableOpacity>
                );
              })}
            </View>
          </View>

          {/* Action Buttons */}
          <View style={styles.actionButtonsRow}>
            <TouchableOpacity
              style={[styles.actionBtn, { backgroundColor: colors.primary }]}
              onPress={() => handleApplyExtension()}
              disabled={isChecking}
              activeOpacity={0.8}>
              <Ionicons name="checkmark-circle-outline" size={16} color="#FFFFFF" />
              <Text style={styles.primaryBtnText}>Áp dụng đuôi mới</Text>
            </TouchableOpacity>

            <TouchableOpacity
              style={[
                styles.actionBtn,
                {
                  backgroundColor: isDark
                    ? 'rgba(255, 255, 255, 0.08)'
                    : 'rgba(0, 0, 0, 0.06)',
                },
              ]}
              onPress={handleResetDefault}
              activeOpacity={0.8}>
              <Ionicons name="reload-outline" size={16} color={colors.textSecondary} />
              <Text style={[styles.secondaryBtnText, { color: colors.text }]}>Về mặc định (.la)</Text>
            </TouchableOpacity>
          </View>
        </View>

        {/* SECTION 5: DATA & STORAGE MANAGEMENT */}
        <Text style={[styles.sectionTitle, { color: colors.textSecondary }]}>
          QUẢN LÝ DỮ LIỆU & BỘ NHỚ
        </Text>
        <View
          style={[
            styles.cardGroup,
            { backgroundColor: colors.card, borderColor: colors.cardBorder },
          ]}>
          <TouchableOpacity
            style={styles.settingRow}
            onPress={handleClearHistory}
            activeOpacity={0.7}>
            <View style={styles.settingRowLeft}>
              <View
                style={[
                  styles.settingIconBox,
                  { backgroundColor: 'rgba(255, 107, 107, 0.15)' },
                ]}>
                <Ionicons name="time-outline" size={18} color="#FF6B6B" />
              </View>
              <View>
                <Text style={[styles.settingRowTitle, { color: colors.text }]}>
                  Xóa lịch sử đã xem
                </Text>
                <Text style={[styles.settingRowDesc, { color: colors.textSecondary }]}>
                  Dọn dẹp danh sách các video đã xem
                </Text>
              </View>
            </View>
            <Ionicons name="chevron-forward" size={18} color={colors.textMuted} />
          </TouchableOpacity>

          <View style={[styles.rowDivider, { borderTopColor: colors.border }]} />

          <TouchableOpacity
            style={styles.settingRow}
            onPress={handleClearFavorites}
            activeOpacity={0.7}>
            <View style={styles.settingRowLeft}>
              <View
                style={[
                  styles.settingIconBox,
                  { backgroundColor: colors.primaryAlpha },
                ]}>
                <Ionicons name="bookmark-outline" size={18} color={colors.primary} />
              </View>
              <View>
                <Text style={[styles.settingRowTitle, { color: colors.text }]}>
                  Xóa danh sách yêu thích
                </Text>
                <Text style={[styles.settingRowDesc, { color: colors.textSecondary }]}>
                  Làm trống thư viện phim đã lưu
                </Text>
              </View>
            </View>
            <Ionicons name="chevron-forward" size={18} color={colors.textMuted} />
          </TouchableOpacity>
        </View>

        {/* SECTION 6: APP INFO */}
        <View style={styles.infoCard}>
          <Ionicons name="tv-outline" size={24} color={colors.textSecondary} />
          <Text style={[styles.infoAppName, { color: colors.text }]}>HzTube - Apple TV Edition</Text>
          <Text style={[styles.infoVersion, { color: colors.textMuted }]}>
            Phiên bản 1.0.0 (Expo SDK 57)
          </Text>
          <Text style={[styles.infoNote, { color: colors.textSecondary }]}>
            Tùy biến giao diện Tối/Sáng, thay đổi màu nhấn hệ thống và tự động tìm kiếm máy chủ nhanh nhất bất cứ lúc nào.
          </Text>
        </View>
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  scrollContent: {
    paddingHorizontal: 16,
  },
  header: {
    marginBottom: 16,
  },
  badge: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingHorizontal: 8,
    paddingVertical: 3,
    borderRadius: 6,
    alignSelf: 'flex-start',
    marginBottom: 6,
    borderWidth: 1,
  },
  badgeText: {
    fontSize: 10,
    fontWeight: '800',
    letterSpacing: 0.6,
  },
  title: {
    fontSize: 26,
    fontWeight: '900',
    letterSpacing: -0.5,
  },
  subtitle: {
    fontSize: 13,
    lineHeight: 18,
    fontWeight: '500',
    marginTop: 4,
  },
  sectionTitle: {
    fontSize: 12,
    fontWeight: '700',
    letterSpacing: 0.8,
    marginBottom: 10,
    marginLeft: 4,
  },
  groupSubtitle: {
    fontSize: 11,
    fontWeight: '700',
    letterSpacing: 0.6,
    marginBottom: 10,
  },
  cardGroup: {
    borderRadius: 16,
    borderWidth: 1,
    overflow: 'hidden',
    marginBottom: 24,
    padding: 16,
  },
  themeModeGrid: {
    flexDirection: 'row',
    gap: 8,
  },
  themeModeCard: {
    flex: 1,
    alignItems: 'center',
    paddingVertical: 12,
    paddingHorizontal: 4,
    borderRadius: 12,
    borderWidth: 1.5,
    borderColor: 'transparent',
  },
  themeIconCircle: {
    width: 32,
    height: 32,
    borderRadius: 16,
    alignItems: 'center',
    justifyContent: 'center',
    backgroundColor: 'rgba(142, 146, 162, 0.15)',
    marginBottom: 6,
  },
  themeModeLabel: {
    fontSize: 12,
    fontWeight: '600',
    marginBottom: 2,
  },
  themeModeDesc: {
    fontSize: 9,
    textAlign: 'center',
  },
  accentSectionDivider: {
    marginTop: 18,
    paddingTop: 16,
    borderTopWidth: 1,
    borderTopColor: 'rgba(255, 255, 255, 0.05)',
  },
  accentColorsRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
  },
  accentItem: {
    alignItems: 'center',
    flex: 1,
  },
  accentCircle: {
    width: 34,
    height: 34,
    borderRadius: 17,
    alignItems: 'center',
    justifyContent: 'center',
    marginBottom: 6,
  },
  accentCircleSelected: {
    borderWidth: 2.5,
    transform: [{ scale: 1.1 }],
  },
  accentName: {
    fontSize: 10,
    fontWeight: '500',
  },
  card: {
    borderRadius: 16,
    borderWidth: 1,
    padding: 16,
    marginBottom: 24,
  },
  cardHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
  },
  cardIconBox: {
    width: 40,
    height: 40,
    borderRadius: 12,
    alignItems: 'center',
    justifyContent: 'center',
  },
  cardLabel: {
    fontSize: 11,
    fontWeight: '700',
    letterSpacing: 0.8,
  },
  activeUrlText: {
    fontSize: 17,
    fontWeight: '700',
    marginTop: 2,
  },
  statusRow: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    marginTop: 14,
    paddingTop: 12,
    borderTopWidth: 1,
  },
  statusIndicator: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    flex: 1,
  },
  statusDot: {
    width: 8,
    height: 8,
    borderRadius: 4,
  },
  statusDotGreen: {
    backgroundColor: '#30D158',
  },
  statusDotRed: {
    backgroundColor: '#FF453A',
  },
  statusDotGray: {
    backgroundColor: '#8E92A2',
  },
  statusText: {
    fontSize: 12,
    fontWeight: '500',
    flex: 1,
  },
  pingButton: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 5,
    paddingHorizontal: 12,
    paddingVertical: 6,
    borderRadius: 14,
  },
  pingButtonText: {
    fontSize: 12,
    fontWeight: '600',
  },
  autoDetectHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    marginBottom: 14,
  },
  radarIconBox: {
    width: 36,
    height: 36,
    borderRadius: 10,
    alignItems: 'center',
    justifyContent: 'center',
  },
  autoDetectTitle: {
    fontSize: 15,
    fontWeight: '700',
  },
  autoDetectDesc: {
    fontSize: 12,
    lineHeight: 17,
    marginTop: 2,
  },
  autoDetectBtn: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    paddingVertical: 13,
    borderRadius: 12,
  },
  autoDetectBtnText: {
    color: '#FFFFFF',
    fontSize: 14,
    fontWeight: '700',
  },
  discoveredContainer: {
    marginTop: 14,
    paddingTop: 12,
    borderTopWidth: 1,
  },
  discoveredLabel: {
    fontSize: 11,
    fontWeight: '600',
    marginBottom: 8,
  },
  discoveredRow: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 8,
  },
  discoveredPill: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    paddingHorizontal: 10,
    paddingVertical: 6,
    borderRadius: 12,
    borderWidth: 1,
  },
  miniDot: {
    width: 6,
    height: 6,
    borderRadius: 3,
  },
  discoveredText: {
    fontSize: 12,
    fontWeight: '600',
  },
  inputInstruction: {
    fontSize: 12,
    marginBottom: 12,
  },
  domainInputRow: {
    flexDirection: 'row',
    alignItems: 'center',
    borderRadius: 12,
    borderWidth: 1,
    overflow: 'hidden',
    marginBottom: 14,
  },
  prefixBadge: {
    paddingHorizontal: 14,
    paddingVertical: 12,
    borderRightWidth: 1,
  },
  prefixText: {
    fontSize: 15,
    fontWeight: '700',
    letterSpacing: 0.5,
  },
  extensionInput: {
    flex: 1,
    fontSize: 15,
    fontWeight: '600',
    paddingHorizontal: 14,
    paddingVertical: 12,
  },
  chipsContainer: {
    marginBottom: 16,
  },
  chipsLabel: {
    fontSize: 11,
    fontWeight: '600',
    marginBottom: 8,
  },
  chipsList: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    gap: 8,
  },
  chip: {
    paddingHorizontal: 12,
    paddingVertical: 6,
    borderRadius: 14,
    borderWidth: 1,
  },
  chipText: {
    fontSize: 12,
    fontWeight: '600',
  },
  actionButtonsRow: {
    flexDirection: 'row',
    gap: 10,
  },
  actionBtn: {
    flex: 1,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
    paddingVertical: 12,
    borderRadius: 12,
  },
  primaryBtnText: {
    color: '#FFFFFF',
    fontSize: 13,
    fontWeight: '700',
  },
  secondaryBtnText: {
    fontSize: 13,
    fontWeight: '600',
  },
  rowDivider: {
    borderTopWidth: 1,
  },
  settingRow: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingVertical: 12,
    paddingHorizontal: 4,
  },
  settingRowLeft: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    flex: 1,
  },
  settingIconBox: {
    width: 36,
    height: 36,
    borderRadius: 10,
    alignItems: 'center',
    justifyContent: 'center',
  },
  settingRowTitle: {
    fontSize: 14,
    fontWeight: '600',
  },
  settingRowDesc: {
    fontSize: 11,
    marginTop: 2,
  },
  infoCard: {
    alignItems: 'center',
    paddingVertical: 24,
    paddingHorizontal: 16,
    marginTop: 6,
  },
  infoAppName: {
    fontSize: 15,
    fontWeight: '700',
    marginTop: 10,
  },
  infoVersion: {
    fontSize: 12,
    marginTop: 4,
  },
  infoNote: {
    fontSize: 11,
    textAlign: 'center',
    lineHeight: 16,
    marginTop: 10,
    paddingHorizontal: 20,
  },
});
