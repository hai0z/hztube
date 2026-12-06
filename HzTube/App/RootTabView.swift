import SwiftUI

struct RootTabView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var bindableStore = store

        ZStack {
            // Genuine Apple iOS 26 Native Liquid Glass Tab Bar (never minimizes)
            TabView(selection: $bindableStore.selectedTab) {
                Tab("Trang chủ", systemImage: "house", value: AppTab.home) {
                    HomeView()
                }

                Tab("Khám phá", systemImage: "safari", value: AppTab.explore) {
                    ExploreView()
                }

                Tab("Thư viện", systemImage: "bookmark", value: AppTab.library) {
                    LibraryView()
                }
                .badge(store.continueWatching.count > 0 ? Text("\(store.continueWatching.count)") : nil)

                Tab("Cài đặt", systemImage: "gearshape", value: AppTab.settings) {
                    SettingsView()
                }

                Tab("Tìm kiếm", systemImage: "magnifyingglass", value: AppTab.search, role: .search) {
                    SearchView()
                }
            }
            .tabBarMinimizeBehavior(.never)

            // Incognito Liquid Glass Transition Overlay
            if let mode = store.incognitoEffect {
                IncognitoOverlayView(mode: mode) {
                    store.dismissIncognitoEffect()
                }
                .zIndex(900)
            }

            // Multitask App Switcher Privacy Shield
            if store.privacyProtection && scenePhase != .active {
                PrivacyOverlayView()
                    .zIndex(1000)
            }
        }
        .overlay(alignment: .top) {
            if let toast = store.toast {
                FloatingToastBanner(toast: toast, accent: store.accentColor) {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        store.toast = nil
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: store.toast?.id)
        .tint(store.accentColor)
        .preferredColorScheme(store.appearanceMode.colorScheme)
    }
}
