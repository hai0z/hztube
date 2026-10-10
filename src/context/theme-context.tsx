import { StorageService } from "@/services/storage";
import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from "react";
import {
  Appearance,
  useColorScheme as useDeviceColorScheme,
} from "react-native";

export type ThemeMode = "dark" | "light" | "system";

export interface AccentColor {
  id: string;
  name: string;
  hex: string;
}

export const ACCENT_COLORS: AccentColor[] = [
  { id: "coffee", name: "Nâu Cà Phê (Coffee)", hex: "#B46E47" },
  { id: "titanium", name: "Xám Titanium (Space Gray)", hex: "#71717A" },
  { id: "fuchsia", name: "Hồng Fuchsia Đậm", hex: "#BE185D" },
  { id: "indigo", name: "Tím Indigo Hiện Đại", hex: "#6366F1" },
  {
    id: "ocean-blue",
    name: "Xanh Biển Sâu (Ocean Sapphire)",
    hex: "#240da8",
  },
  { id: "emerald", name: "Lục Bảo Đậm (Emerald)", hex: "#047857" },
];

export const DEFAULT_ACCENT = "#B46E47";

const applyNativeColorScheme = (mode: ThemeMode) => {
  try {
    if (mode === "system") {
      Appearance.setColorScheme("unspecified");
    } else {
      Appearance.setColorScheme(mode);
    }
  } catch {
    // ignore
  }
};

export interface AppThemeColors {
  background: string;
  card: string;
  cardBorder: string;
  text: string;
  textSecondary: string;
  textMuted: string;
  border: string;
  primary: string;
  primaryAlpha: string;
  navBackground: string;
}

interface ThemeContextType {
  themeMode: ThemeMode;
  setThemeMode: (mode: ThemeMode) => Promise<void>;
  accentColor: string;
  setAccentColor: (color: string) => Promise<void>;
  isDark: boolean;
  colors: AppThemeColors;
}

const ThemeContext = createContext<ThemeContextType | null>(null);

export function AppThemeProvider({ children }: { children: React.ReactNode }) {
  const deviceColorScheme = useDeviceColorScheme();
  const [themeMode, setThemeModeState] = useState<ThemeMode>("dark");
  const [accentColor, setAccentColorState] = useState<string>(DEFAULT_ACCENT);

  useEffect(() => {
    let isMounted = true;
    Promise.all([
      StorageService.getThemeMode(),
      StorageService.getAccentColor(),
    ])
      .then(([savedMode, savedAccent]) => {
        if (!isMounted) return;
        if (savedMode) {
          setThemeModeState(savedMode);
          applyNativeColorScheme(savedMode);
        } else {
          applyNativeColorScheme("dark");
        }
        if (savedAccent) setAccentColorState(savedAccent);
      })
      .catch(() => {});

    return () => {
      isMounted = false;
    };
  }, []);

  const setThemeMode = useCallback(async (mode: ThemeMode) => {
    setThemeModeState(mode);
    applyNativeColorScheme(mode);
    await StorageService.setThemeMode(mode);
  }, []);

  const setAccentColor = useCallback(async (color: string) => {
    setAccentColorState(color);
    await StorageService.setAccentColor(color);
  }, []);

  const isDark = useMemo(() => {
    if (themeMode === "system") {
      return deviceColorScheme !== "light";
    }
    return themeMode === "dark";
  }, [themeMode, deviceColorScheme]);

  const colors = useMemo<AppThemeColors>(() => {
    if (isDark) {
      return {
        background: "#08090C",
        card: "rgba(255, 255, 255, 0.04)",
        cardBorder: "rgba(255, 255, 255, 0.08)",
        text: "#FFFFFF",
        textSecondary: "#8E92A2",
        textMuted: "#5A5E73",
        border: "rgba(255, 255, 255, 0.06)",
        primary: accentColor,
        primaryAlpha: `${accentColor}40`, // ~25% opacity - đậm đà, sắc nét, rõ ràng
        navBackground: "rgba(8, 9, 12, 0.85)",
      };
    }
    return {
      background: "#F5F6FA",
      card: "#FFFFFF",
      cardBorder: "rgba(0, 0, 0, 0.06)",
      text: "#12141A",
      textSecondary: "#6B7280",
      textMuted: "#9CA3AF",
      border: "rgba(0, 0, 0, 0.08)",
      primary: accentColor,
      primaryAlpha: `${accentColor}26`,
      navBackground: "rgba(255, 255, 255, 0.85)",
    };
  }, [isDark, accentColor]);

  const value = useMemo(
    () => ({
      themeMode,
      setThemeMode,
      accentColor,
      setAccentColor,
      isDark,
      colors,
    }),
    [themeMode, setThemeMode, accentColor, setAccentColor, isDark, colors],
  );

  return (
    <ThemeContext.Provider value={value}>{children}</ThemeContext.Provider>
  );
}

export function useAppTheme() {
  const context = useContext(ThemeContext);
  if (!context) {
    throw new Error("useAppTheme must be used within an AppThemeProvider");
  }
  return context;
}
