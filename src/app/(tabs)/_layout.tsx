import { useAppTheme } from "@/context/theme-context";
import { NativeTabs } from "expo-router/unstable-native-tabs";

export default function TabLayout() {
  const { colors, isDark } = useAppTheme();

  return (
    <NativeTabs
      disableTransparentOnScrollEdge={true}
      blurEffect={
        isDark ? "systemChromeMaterialDark" : "systemChromeMaterialLight"
      }
      backgroundColor={colors.background}
      tintColor={colors.primary}
      shadowColor={colors.border}
      iconColor={{
        default: colors.textSecondary,
        selected: colors.primary,
      }}
      labelStyle={{
        selected: { color: colors.primary, fontWeight: "bold" },
        default: { color: colors.textSecondary },
      }}
    >
      {/* 1. Trang chủ */}
      <NativeTabs.Trigger name="index">
        <NativeTabs.Trigger.Label>Trang chủ</NativeTabs.Trigger.Label>
        <NativeTabs.Trigger.Icon
          sf={{ default: "homekit", selected: "homekit" }}
          md="home"
        />
      </NativeTabs.Trigger>

      {/* 2. Khám phá */}
      <NativeTabs.Trigger name="explore">
        <NativeTabs.Trigger.Label>Khám phá</NativeTabs.Trigger.Label>
        <NativeTabs.Trigger.Icon
          sf={{ default: "safari", selected: "safari.fill" }}
          md="explore"
        />
      </NativeTabs.Trigger>

      {/* 3. Tìm kiếm */}
      <NativeTabs.Trigger name="search">
        <NativeTabs.Trigger.Label>Tìm kiếm</NativeTabs.Trigger.Label>
        <NativeTabs.Trigger.Icon
          sf={{ default: "magnifyingglass", selected: "magnifyingglass" }}
          md="search"
        />
      </NativeTabs.Trigger>

      {/* 4. Thư viện */}
      <NativeTabs.Trigger name="library">
        <NativeTabs.Trigger.Label>Thư viện</NativeTabs.Trigger.Label>
        <NativeTabs.Trigger.Icon
          sf={{ default: "bookmark", selected: "bookmark.fill" }}
          md="bookmark"
        />
      </NativeTabs.Trigger>

      {/* 4. Cài đặt */}
      <NativeTabs.Trigger name="settings">
        <NativeTabs.Trigger.Label>Cài đặt</NativeTabs.Trigger.Label>
        <NativeTabs.Trigger.Icon
          sf={{ default: "gearshape", selected: "gearshape.fill" }}
          md="settings"
        />
      </NativeTabs.Trigger>
    </NativeTabs>
  );
}
