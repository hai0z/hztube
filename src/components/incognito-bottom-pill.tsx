import { usePrivacy } from "@/context/privacy-context";
import { Ionicons } from "@expo/vector-icons";
import * as Haptics from "expo-haptics";
import { usePathname } from "expo-router";
import {
  Platform,
  StyleSheet,
  Text,
  TouchableOpacity,
  View,
} from "react-native";
import { useSafeAreaInsets } from "react-native-safe-area-context";

export function IncognitoBottomPill() {
  const insets = useSafeAreaInsets();
  const pathname = usePathname();
  const { isIncognito, setIncognito } = usePrivacy();

  if (!isIncognito) return null;

  const isDetail = pathname?.includes("detail");
  const bottom = isDetail
    ? Math.max(insets.bottom, 16) + 52
    : Math.max(insets.bottom, 10) + 52;

  const handleTurnOff = () => {
    if (Platform.OS !== "web") {
      Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Light);
    }
    setIncognito(false);
  };

  return (
    <View style={[styles.wrapper, { bottom }]} pointerEvents="box-none">
      <View style={styles.pill}>
        <View style={styles.infoRow}>
          <View style={styles.iconCircle}>
            <Ionicons name="glasses" size={14} color="#C084FC" />
          </View>
          <Text style={styles.label}>Đang bật ẩn danh</Text>
        </View>

        <View style={styles.separator} />

        <TouchableOpacity
          onPress={handleTurnOff}
          style={styles.closeAction}
          activeOpacity={0.75}
          hitSlop={{ top: 10, bottom: 10, left: 10, right: 10 }}
          accessibilityLabel="Tắt chế độ ẩn danh"
        >
          <Text style={styles.turnOffText}>Tắt</Text>
          <Ionicons name="close" size={12} color="#E9D5FF" />
        </TouchableOpacity>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrapper: {
    position: "absolute",
    left: 0,
    right: 0,
    alignItems: "center",
    zIndex: 9998,
  },
  pill: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
    backgroundColor: "rgba(38, 10, 68, 0.94)",
    borderWidth: 1,
    borderColor: "rgba(192, 132, 252, 0.45)",
    paddingHorizontal: 12,
    paddingVertical: 7,
    borderRadius: 22,
    shadowColor: "#A855F7",
    shadowOffset: { width: 0, height: 3 },
    shadowOpacity: 0.35,
    shadowRadius: 8,
    elevation: 6,
  },
  infoRow: {
    flexDirection: "row",
    alignItems: "center",
    gap: 6,
  },
  iconCircle: {
    width: 20,
    height: 20,
    borderRadius: 10,
    backgroundColor: "rgba(168, 85, 247, 0.25)",
    alignItems: "center",
    justifyContent: "center",
  },
  label: {
    color: "#F3E8FF",
    fontSize: 12,
    fontWeight: "700",
    letterSpacing: 0.2,
  },
  separator: {
    width: 1,
    height: 12,
    backgroundColor: "rgba(192, 132, 252, 0.35)",
  },
  closeAction: {
    flexDirection: "row",
    alignItems: "center",
    gap: 3,
    paddingHorizontal: 4,
    paddingVertical: 2,
  },
  turnOffText: {
    color: "#E9D5FF",
    fontSize: 11.5,
    fontWeight: "800",
  },
});
