# HzTube — Native SwiftUI (iOS 26 Liquid Glass)

Ứng dụng xem video iOS thuần viết hoàn toàn bằng **Swift & SwiftUI** chuẩn **Apple Human Interface Guidelines**, ứng dụng trọn bộ hệ thống thiết kế và hiệu ứng **iOS 26 Liquid Glass**.

## Điểm nổi bật

- **iOS 26 Liquid Glass UI & Animations**
  - Thanh tab nổi Liquid Glass (`TabView` + `Tab(..., role: .search)` + `.tabBarMinimizeBehavior(.onScrollDown)`).
  - Nhóm nút và thanh danh mục dùng `GlassEffectContainer`, `.glassEffect(_:in:)`, `.glassEffectID(_:in:)`, `.buttonStyle(.glass)` & `.buttonStyle(.glassProminent)` với hiệu ứng morph mượt mà.
  - Chuyển cảnh phóng to thẻ chuẩn Apple TV (`matchedTransitionSource` + `.navigationTransition(.zoom)`).
  - Hiệu ứng chiều sâu cuộn ngang (`.scrollTransition`), biên cuộn mềm (`.scrollEdgeEffectStyle(.soft, for: .all)`), và SF Symbols động (`.symbolEffect(.bounce)`).
- **Trình phát Video Native (`AVFoundation` / `AVKit`)**
  - Phát HLS trực tiếp với HTTP headers (`Referer`, `Origin`, `User-Agent`) thông qua `AVURLAsset`.
  - Hỗ trợ **Picture-in-Picture (PiP)**, **AirPlay** (`AVRoutePickerView`), tua nhanh ±10 giây chạm đúp với vòng sáng Liquid Glass, thanh tua tương tác có nhãn thời gian nổi, khóa màn hình, chỉnh tốc độ (`0.5x – 2.0x`), đổi chất lượng (`4K / 1080p / 720p / 480p`), tỷ lệ Fit/Fill và xoay ngang toàn màn hình thật.
- **Bảo mật & Quyền riêng tư**
  - **Chế độ ẩn danh (Incognito)** với hiệu ứng sóng xung kích Liquid Glass, ngừng lưu lịch sử xem, tiến độ và từ khóa tìm kiếm.
  - **Bảo vệ màn hình đa nhiệm**: Tự động làm mờ bằng kính bảo mật khi chuyển sang App Switcher.
- **Tự động dò tìm tên miền thông minh**
  - Tra cứu Google & Bing kết hợp đo độ trễ song song (Swift Concurrency `TaskGroup`) để tự động chọn máy chủ nhanh nhất, kèm đổi đuôi thủ công và kiểm tra kết nối trực tiếp.

## Yêu cầu hệ thống

- **Xcode 26+** & **iOS 26.0+ SDK**
- **XcodeGen** (`brew install xcodegen`)
- Dependency SPM duy nhất: [`SwiftSoup`](https://github.com/scinfu/SwiftSoup) (tự động tải khi build)

## Khởi tạo & Build trên macOS

```bash
brew install xcodegen
xcodegen generate
open HzTube.xcodeproj
```

## Build tự động trên GitHub Actions

File `.github/workflows/build-ios-swift-ipa.yml` tự động chạy khi push lên nhánh `master` / `main` hoặc chạy thủ công qua **Actions → Build iOS Unsigned IPA (HzTube Swift Native) → Run workflow**:
1. Chạy trên runner `macos-26` (Apple Silicon + Xcode 26, miễn phí cho repo public; có thể đổi runner hoặc `bundle_id` khi chạy `workflow_dispatch`).
2. Tự chọn Xcode 26+, cài `xcodegen`, sinh `HzTube.xcodeproj` từ `project.yml` và tải SPM `SwiftSoup`.
3. Build bản Release arm64 không ký, xóa `_CodeSignature` và đóng gói `HzTube-unsigned.ipa`.
4. Upload Artifact (lưu 30 ngày) và phát hành link tải trực tiếp tại GitHub Release tag `swift-latest` (không cần giải nén ZIP).

## Build tự động (Codemagic CI)

File `codemagic.yaml` đã được cấu hình sẵn workflow `swiftui-ios-unsigned`:
1. Cài đặt `xcodegen` và sinh `HzTube.xcodeproj` từ `project.yml`.
2. Giải quyết Swift Package (`SwiftSoup`).
3. Build bản Release không ký (`CODE_SIGNING_ALLOWED=NO`) và đóng gói thành `app-unsigned.ipa`.
