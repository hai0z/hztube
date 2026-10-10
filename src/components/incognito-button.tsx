import { usePrivacy } from "@/context/privacy-context";
import { useAppTheme } from "@/context/theme-context";
import { Ionicons } from "@expo/vector-icons";
import * as Haptics from "expo-haptics";
import {
  Platform,
  StyleSheet,
  Text,
  TouchableOpacity,
  View
} from "react-native";

interface IncognitoButtonProps {
  showLabel?: boolean;
  size?: "small" | "medium";
}

export function IncognitoButton({
  showLabel = true,
  size = "medium",
}: IncognitoButtonProps) {
  const { colors, isDark } = useAppTheme();
  const { isIncognito, toggleIncognito } = usePrivacy();

  const handlePress = async () => {
    if (Platform.OS !== "web") {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    }
    await toggleIncognito();
  };

  const isSmall = size === "small";

  return (
    <TouchableOpacity
      style={[
        styles.container,
        isSmall && styles.containerSmall,
        {
          backgroundColor: isIncognito
            ? isDark
              ? "rgba(168, 85, 247, 0.18)"
              : "rgba(168, 85, 247, 0.12)"
            : colors.card,
          borderColor: isIncognito ? "#A855F7" : colors.cardBorder,
        },
      ]}
      onPress={handlePress}
      activeOpacity={0.75}
      accessibilityLabel={
        isIncognito ? "Chế độ ẩn danh đang bật" : "Bật chế độ ẩn danh"
      }
    >
      <View style={styles.iconWrap}>
        <Ionicons
          name={isIncognito ? "glasses" : "glasses-outline"}
          size={isSmall ? 15 : 18}
          color={isIncognito ? "#A855F7" : colors.textSecondary}
        />
        {isIncognito && <View style={styles.activeDot} />}
      </View>

      {showLabel && (
        <Text
          style={[
            styles.label,
            isSmall && styles.labelSmall,
            {
              color: isIncognito ? "#A855F7" : colors.textSecondary,
              fontWeight: isIncognito ? "800" : "600",
            },
          ]}
        >
          {isIncognito ? "Ẩn danh" : "Ẩn danh"}
        </Text>
      )}
    </TouchableOpacity>
  );
}

const styles = StyleSheet.create({
  container: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
    paddingHorizontal: 10,
    paddingVertical: 6,
    borderRadius: 20,
    borderWidth: 1,
  },
  containerSmall: {
    paddingHorizontal: 8,
    paddingVertical: 4,
    borderRadius: 16,
    gap: 4,
  },
  iconWrap: {
    position: "relative",
    alignItems: "center",
    justifyContent: "center",
  },
  activeDot: {
    position: "absolute",
    top: -2,
    right: -2,
    width: 6,
    height: 6,
    borderRadius: 3,
    backgroundColor: "#A855F7",
  },
  label: {
    fontSize: 12,
    letterSpacing: 0.2,
  },
  labelSmall: {
    fontSize: 11,
  },
});
