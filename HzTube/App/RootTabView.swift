import SwiftUI

struct RootTabView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var bindableStore = store

        ZStack {
            TabView(selection: $bindableStore.selectedTab) {
                Tab("Trang chủ", systemImage: "house.fill", value: AppTab.home) {
                    HomeView()
                }

                Tab("Khám phá", systemImage: "safari.fill", value: AppTab.explore) {
                    ExploreView()
                }

                Tab("Thư viện", systemImage: "bookmark.fill", value: AppTab.library) {
                    LibraryView()
                }

                Tab("Cài đặt", systemImage: "gearshape.fill", value: AppTab.settings) {
                    SettingsView()
                }

                Tab("Tìm kiếm", systemImage: "magnifyingglass", value: AppTab.search, role: .search) {
                    SearchView()
                }
            }
            .tabBarMinimizeBehavior(.onScrollDown)

            // Incognito Cinematic Liquid Glass Transition Overlay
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
        .tint(store.accentColor)
        .preferredColorScheme(store.appearanceMode.colorScheme)
    }
}
