import { IncognitoActivationOverlay } from "@/components/incognito-activation-overlay";
import { PrivacyOverlay } from "@/components/privacy-overlay";
import { PrivacyProvider } from "@/context/privacy-context";
import { AppThemeProvider, useAppTheme } from "@/context/theme-context";
import { javhdz } from "@/services/javhdz";
import { StorageService } from "@/services/storage";
import { DarkTheme, DefaultTheme, Stack, ThemeProvider } from "expo-router";
import * as SplashScreen from "expo-splash-screen";
import { StatusBar } from "expo-status-bar";
import { useEffect, useMemo } from "react";
import { GestureHandlerRootView } from "react-native-gesture-handler";

SplashScreen.preventAutoHideAsync().catch(() => {});

function RootLayoutContent() {
  const { colors, isDark } = useAppTheme();

  const navigationTheme = useMemo(
    () => ({
      ...(isDark ? DarkTheme : DefaultTheme),
      colors: {
        ...(isDark ? DarkTheme.colors : DefaultTheme.colors),
        background: colors.background,
        card: colors.card,
        text: colors.text,
        border: colors.border,
        primary: colors.primary,
      },
    }),
    [isDark, colors],
  );

  return (
    <GestureHandlerRootView
      style={{ flex: 1, backgroundColor: colors.background }}
    >
      <ThemeProvider value={navigationTheme}>
        <StatusBar style={isDark ? "light" : "dark"} />
        <Stack
          screenOptions={{
            headerShown: false,
            contentStyle: { backgroundColor: colors.background },
            animation: "fade_from_bottom",
          }}
        >
          <Stack.Screen name="(tabs)" options={{ headerShown: false }} />
          <Stack.Screen
            name="detail"
            options={{
              headerShown: false,
              presentation: "card",
              animation: "ios_from_right",
            }}
          />
          <Stack.Screen
            name="tag"
            options={{
              headerShown: false,
              animation: "slide_from_right",
            }}
          />
        </Stack>
      </ThemeProvider>
      <IncognitoActivationOverlay />
      <PrivacyOverlay />
    </GestureHandlerRootView>
  );
}

export default function RootLayout() {
  useEffect(() => {
    StorageService.getCustomDomain()
      .then((saved) => {
        if (saved) {
          javhdz.setBaseUrl(saved);
        }
      })
      .catch(() => {});
    SplashScreen.hideAsync().catch(() => {});
  }, []);

  return (
    <AppThemeProvider>
      <PrivacyProvider>
        <RootLayoutContent />
      </PrivacyProvider>
    </AppThemeProvider>
  );
}
