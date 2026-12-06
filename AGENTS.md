This is a pure native Swift / SwiftUI iOS 26+ application (`HzTube`).

## Architecture

- **Project generation**: Managed declaratively via `project.yml` (XcodeGen). Do not commit generated `.xcodeproj` files; edit `project.yml` and run `xcodegen generate`.
- **Target**: iOS 26.0+ (`IPHONEOS_DEPLOYMENT_TARGET: 26.0`, Bundle ID `com.hai0z.hztube`).
- **UI & Design**: Pure SwiftUI following Apple Human Interface Guidelines and iOS 26 Liquid Glass (`GlassEffectContainer`, `.glassEffect(_:in:)`, `.glassEffectID(_:in:)`, `.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)`, `Tab(..., role: .search)`, `.tabBarMinimizeBehavior(.onScrollDown)`, `.scrollEdgeEffectStyle(.soft, for: .all)`, `.navigationTransition(.zoom)`).
- **State**: Centralized `@Observable @MainActor` `AppStore` injected via `.environment(store)`.
- **Networking & Parsing**: `JavHDzService` actor using `URLSession` + `SwiftSoup` (SPM) and `ImageCacheService` actor (`NSCache` + `URLCache`).
- **Media Playback**: Native `AVFoundation` / `AVKit` (`AVPlayer`, `AVPlayerLayer`, `AVPictureInPictureController`, `AVRoutePickerView`).

## Build Commands (macOS / CI)

```bash
xcodegen generate
xcodebuild -resolvePackageDependencies -project HzTube.xcodeproj -scheme HzTube
xcodebuild build -project HzTube.xcodeproj -scheme HzTube -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO
```
