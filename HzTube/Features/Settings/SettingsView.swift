import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store

    @State private var extensionInput: String = ""
    @State private var isChecking = false
    @State private var isAutoDetecting = false
    @State private var pingResult: DomainCheckResult?
    @State private var detectedDomains: [DetectedDomain] = []

    // Alert State
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showInfoAlert = false

    @State private var pendingOfflineDomain: String?
    @State private var pendingOfflineExt: String?
    @State private var pendingOfflineError: String?
    @State private var showOfflineSaveConfirm = false

    @State private var showClearHistoryConfirm = false
    @State private var showClearFavoritesConfirm = false
    @State private var showClearContinueConfirm = false

    private let suggestedExtensions = ["la", "net", "vip", "com", "today", "tv"]

    var body: some View {
        NavigationStack {
            Form {
                // SECTION 1: APPEARANCE & ACCENT
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("CHẾ ĐỘ HIỂN THỊ")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                            .tracking(0.6)

                        HStack(spacing: 10) {
                            ForEach(AppearanceMode.allCases) { mode in
                                let isSelected = store.appearanceMode == mode
                                Button {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                        store.setAppearanceMode(mode)
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: mode.symbolName)
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(isSelected ? Color.white : Color.secondary)
                                            .frame(width: 34, height: 34)
                                            .background(
                                                isSelected ? store.accentColor : Color(.tertiarySystemFill),
                                                in: Circle()
                                            )

                                        Text(mode.title)
                                            .font(.caption.weight(isSelected ? .bold : .semibold))
                                            .foregroundStyle(isSelected ? store.accentColor : Color.primary)

                                        Text(mode.subtitle)
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 4)
                                    .background(
                                        isSelected ? store.accentColor.opacity(0.14) : Color(.tertiarySystemGroupedBackground),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(
                                                isSelected ? store.accentColor : Color.clear,
                                                lineWidth: 1.5
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Divider()

                        Text("MÀU NHẤN CHỦ ĐẠO")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                            .tracking(0.6)

                        HStack(spacing: 0) {
                            ForEach(AccentPreset.presets) { preset in
                                let isSelected = store.accentHex.lowercased() == preset.hex.lowercased()
                                Button {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                        store.setAccentHex(preset.hex)
                                    }
                                } label: {
                                    VStack(spacing: 6) {
                                        ZStack {
                                            Circle()
                                                .fill(preset.color.gradient)
                                                .frame(width: 36, height: 36)
                                                .shadow(
                                                    color: preset.color.opacity(isSelected ? 0.65 : 0.25),
                                                    radius: isSelected ? 8 : 3,
                                                    y: 2
                                                )

                                            if isSelected {
                                                Circle()
                                                    .strokeBorder(Color.primary, lineWidth: 2.2)
                                                    .frame(width: 42, height: 42)

                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 13, weight: .black))
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                        .frame(height: 44)

                                        Text(preset.shortName)
                                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                                            .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Giao diện & Chủ đề")
                }

                // SECTION 2: PRIVACY & SECURITY
                Section {
                    Toggle(
                        isOn: Binding(
                            get: { store.privacyProtection },
                            set: { store.setPrivacyProtection($0) }
                        )
                    ) {
                        HStack(spacing: 12) {
                            SettingsIconBadge(symbol: "checkmark.shield.fill", color: store.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Bảo vệ màn hình đa nhiệm")
                                    .font(.subheadline.weight(.semibold))
                                Text("Tự động che mờ khi chuyển ứng dụng (App Switcher)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tint(store.accentColor)

                    Toggle(
                        isOn: Binding(
                            get: { store.isIncognito },
                            set: { store.setIncognito($0) }
                        )
                    ) {
                        HStack(spacing: 12) {
                            SettingsIconBadge(
                                symbol: store.isIncognito ? "eye.slash.fill" : "eyeglasses",
                                color: AppDesign.incognitoPurple
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Chế độ ẩn danh (Incognito)")
                                    .font(.subheadline.weight(.semibold))
                                Text("Không lưu lịch sử xem, tiến độ video và từ khóa tìm kiếm")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tint(AppDesign.incognitoPurple)
                } header: {
                    Text("Bảo mật & Quyền riêng tư")
                }

                // SECTION 3: ACTIVE SERVER STATUS
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            SettingsIconBadge(symbol: "server.rack", color: store.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("TÊN MIỀN ĐANG KÍCH HOẠT")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.secondary)
                                Text(store.currentBaseURL)
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }

                        Divider()

                        HStack(spacing: 10) {
                            Circle()
                                .fill(statusDotColor)
                                .frame(width: 9, height: 9)

                            Text(statusMessage)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)

                            Spacer()

                            Button {
                                Task { await testConnection(url: store.currentBaseURL) }
                            } label: {
                                HStack(spacing: 5) {
                                    if isChecking {
                                        ProgressView()
                                            .controlSize(.mini)
                                    } else {
                                        Image(systemName: "arrow.clockwise")
                                            .font(.caption.weight(.bold))
                                    }
                                    Text("Kiểm tra")
                                        .font(.caption.weight(.semibold))
                                }
                            }
                            .buttonStyle(.glass)
                            .disabled(isChecking)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Máy chủ & Tên miền")
                }

                // SECTION 4: SMART AUTO-DETECT
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            SettingsIconBadge(symbol: "sparkles", color: store.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Dò tìm qua Google & Bing")
                                    .font(.subheadline.weight(.bold))
                                Text("Tự động tra cứu \"javhdz\" và kết nối máy chủ phản hồi nhanh nhất.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Button {
                            Task { await runAutoDetect() }
                        } label: {
                            HStack(spacing: 8) {
                                if isAutoDetecting {
                                    ProgressView()
                                        .tint(.white)
                                        .controlSize(.small)
                                    Text("Đang tra cứu & đo tốc độ...")
                                        .font(.subheadline.weight(.bold))
                                } else {
                                    Image(systemName: "magnifyingglass")
                                        .font(.subheadline.weight(.bold))
                                    Text("Tìm & Kết nối tự động")
                                        .font(.subheadline.weight(.bold))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(store.accentColor)
                        .disabled(isAutoDetecting)

                        if !detectedDomains.isEmpty {
                            Divider()
                            Text("Máy chủ đang online (\(detectedDomains.count)):")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                                ForEach(detectedDomains) { item in
                                    let isActive = store.currentBaseURL.lowercased() == item.url.lowercased()
                                    Button {
                                        HapticEngine.selection()
                                        store.applyCustomDomain(item.url)
                                        extensionInput = item.extensionName
                                        Task { await testConnection(url: item.url) }
                                    } label: {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(item.latencyMs < 1000 ? AppDesign.successGreen : AppDesign.warningYellow)
                                                .frame(width: 6, height: 6)
                                            Text(".\(item.extensionName) (\(item.latencyMs)ms)")
                                                .font(.caption.weight(isActive ? .bold : .semibold))
                                                .foregroundStyle(isActive ? store.accentColor : Color.primary)
                                        }
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(
                                            isActive ? store.accentColor.opacity(0.16) : Color(.tertiarySystemFill),
                                            in: Capsule()
                                        )
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(isActive ? store.accentColor : Color.clear, lineWidth: 1)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Tự động dò tìm thông minh")
                }

                // SECTION 5: MANUAL EXTENSION INPUT
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 0) {
                            Text("https://javhdz.")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(store.accentColor)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(store.accentColor.opacity(0.14))

                            TextField("ví dụ: la, net, vip", text: $extensionInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 12)
                                .onChange(of: extensionInput) { _, newValue in
                                    let sanitized = newValue
                                        .replacingOccurrences(of: #"^[./]+"#, with: "", options: .regularExpression)
                                        .lowercased()
                                    if sanitized != newValue {
                                        extensionInput = sanitized
                                    }
                                }
                        }
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.75)
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Gợi ý nhanh:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                                ForEach(suggestedExtensions, id: \.self) { ext in
                                    let isActive = extensionInput.lowercased() == ext
                                    Button {
                                        HapticEngine.selection()
                                        extensionInput = ext
                                        Task { await applyExtension(ext) }
                                    } label: {
                                        Text(".\(ext)")
                                            .font(.caption.weight(isActive ? .bold : .semibold))
                                            .foregroundStyle(isActive ? store.accentColor : Color.primary)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(
                                                isActive ? store.accentColor.opacity(0.16) : Color(.tertiarySystemFill),
                                                in: Capsule()
                                            )
                                            .overlay(
                                                Capsule()
                                                    .strokeBorder(isActive ? store.accentColor : Color.clear, lineWidth: 1)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        HStack(spacing: 10) {
                            Button {
                                Task { await applyExtension(extensionInput) }
                            } label: {
                                Label("Áp dụng", systemImage: "checkmark.circle.fill")
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(store.accentColor)
                            .disabled(isChecking)

                            Button {
                                resetDefaultDomain()
                            } label: {
                                Label("Mặc định (.la)", systemImage: "arrow.counterclockwise")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.glass)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Đổi đuôi thủ công")
                }

                // SECTION 6: DATA & STORAGE MANAGEMENT
                Section {
                    Button(role: .destructive) {
                        HapticEngine.notification(.warning)
                        showClearContinueConfirm = true
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBadge(symbol: "play.circle.fill", color: .orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Xóa danh sách tiếp tục xem")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("Xóa tiến độ của \(store.continueWatching.count) video đang xem dở")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(store.continueWatching.count)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button(role: .destructive) {
                        HapticEngine.notification(.warning)
                        showClearHistoryConfirm = true
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBadge(symbol: "clock.fill", color: AppDesign.dangerRed)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Xóa lịch sử đã xem")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("Dọn dẹp \(store.history.count) video đã xem gần đây")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(store.history.count)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button(role: .destructive) {
                        HapticEngine.notification(.warning)
                        showClearFavoritesConfirm = true
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBadge(symbol: "heart.fill", color: AppDesign.heartPink)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Xóa danh sách yêu thích")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("Làm trống \(store.favorites.count) phim đã lưu")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(store.favorites.count)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Quản lý dữ liệu & Bộ nhớ")
                }

                // SECTION 7: APP INFO FOOTER
                Section {
                    VStack(spacing: 8) {
                        BrandWordmarkView(badgeText: "LIQUID GLASS", fontSize: 22)
                        Text("HzTube — Native SwiftUI Edition")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text("Phiên bản 2.0.0 • iOS 26 Native SwiftUI")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Thiết kế chuẩn Apple Human Interface Guidelines, hỗ trợ Liquid Glass, Picture-in-Picture, AirPlay và tự động dò tìm máy chủ.")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .listRowBackground(Color.clear)
            }
            .scrollEdgeEffectStyle(.soft, for: .all)
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.large)
            .onAppear {
                if extensionInput.isEmpty {
                    extensionInput = store.currentDomainExtension
                }
            }
            .task {
                if pingResult == nil {
                    await testConnection(url: store.currentBaseURL)
                }
            }
            .alert(alertTitle, isPresented: $showInfoAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
            .alert("Cảnh báo kết nối", isPresented: $showOfflineSaveConfirm) {
                Button("Hủy", role: .cancel) {}
                Button("Vẫn lưu", role: .destructive) {
                    if let domain = pendingOfflineDomain, let ext = pendingOfflineExt {
                        store.applyCustomDomain(domain)
                        extensionInput = ext
                        pingResult = DomainCheckResult(success: false, latencyMs: 0, error: pendingOfflineError)
                    }
                }
            } message: {
                Text("Không thể kết nối đến \(pendingOfflineDomain ?? "") (\(pendingOfflineError ?? "Timeout")).\nBạn có muốn vẫn lưu tên miền này không?")
            }
            .alert("Xóa danh sách tiếp tục xem", isPresented: $showClearContinueConfirm) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa tất cả", role: .destructive) {
                    store.clearContinueWatching()
                }
            } message: {
                Text("Bạn có chắc chắn muốn xóa toàn bộ tiến trình đang xem dở?")
            }
            .alert("Xóa lịch sử xem", isPresented: $showClearHistoryConfirm) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa ngay", role: .destructive) {
                    store.clearHistory()
                }
            } message: {
                Text("Bạn có chắc chắn muốn xóa toàn bộ lịch sử xem không?")
            }
            .alert("Xóa danh sách yêu thích", isPresented: $showClearFavoritesConfirm) {
                Button("Hủy", role: .cancel) {}
                Button("Xóa tất cả", role: .destructive) {
                    store.clearFavorites()
                }
            } message: {
                Text("Bạn có chắc chắn muốn xóa tất cả phim trong danh sách yêu thích?")
            }
        }
    }

    // MARK: - Computed Status

    private var statusDotColor: Color {
        if isChecking { return .secondary }
        guard let pingResult else { return .secondary }
        return pingResult.success ? AppDesign.successGreen : AppDesign.dangerRed
    }

    private var statusMessage: String {
        if isChecking { return "Đang kiểm tra kết nối..." }
        guard let pingResult else { return "Chưa kiểm tra" }
        if pingResult.success {
            return "Hoạt động tốt (\(pingResult.latencyMs)ms)"
        }
        return "Mất kết nối (\(pingResult.error ?? "Lỗi"))"
    }

    // MARK: - Domain Operations

    private func testConnection(url: String) async {
        isChecking = true
        HapticEngine.impact(.light)
        let result = await JavHDzService.shared.checkDomain(url)
        pingResult = result
        isChecking = false
        HapticEngine.notification(result.success ? .success : .error)
    }

    private func runAutoDetect() async {
        isAutoDetecting = true
        HapticEngine.impact(.medium)
        let result = await JavHDzService.shared.smartAutoDetectDomain()
        isAutoDetecting = false

        if let best = result.best {
            detectedDomains = result.allWorking
            store.applyCustomDomain(best.url)
            extensionInput = best.extensionName
            pingResult = DomainCheckResult(success: true, latencyMs: best.latencyMs, error: nil)
            HapticEngine.notification(.success)

            let sourceText = best.source == .search
                ? "Tìm thấy từ kết quả tìm kiếm"
                : "Máy chủ phản hồi nhanh nhất"
            alertTitle = "Đã tìm thấy tên miền tối ưu!"
            alertMessage = "Đã tra cứu Google & Bing và kết nối thành công:\n\(best.url)\nĐộ trễ: \(best.latencyMs)ms (\(sourceText))"
            showInfoAlert = true
        } else {
            HapticEngine.notification(.error)
            alertTitle = "Không tìm thấy"
            alertMessage = result.error ?? "Không thể kết nối đến máy chủ nào lúc này."
            showInfoAlert = true
        }
    }

    private func applyExtension(_ raw: String) async {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"^[./]+"#, with: "", options: .regularExpression)
            .lowercased()

        guard !cleaned.isEmpty else {
            alertTitle = "Thông báo"
            alertMessage = "Vui lòng nhập đuôi tên miền (ví dụ: la, net, vip)"
            showInfoAlert = true
            return
        }

        let newDomain = "https://javhdz.\(cleaned)"
        isChecking = true
        HapticEngine.impact(.light)
        let result = await JavHDzService.shared.checkDomain(newDomain)
        isChecking = false

        if result.success {
            store.applyCustomDomain(newDomain)
            extensionInput = cleaned
            pingResult = result
            HapticEngine.notification(.success)
            alertTitle = "Đổi thành công"
            alertMessage = "Đã kích hoạt tên miền:\n\(newDomain)\nĐộ trễ phản hồi: \(result.latencyMs)ms"
            showInfoAlert = true
        } else {
            HapticEngine.notification(.warning)
            pendingOfflineDomain = newDomain
            pendingOfflineExt = cleaned
            pendingOfflineError = result.error
            showOfflineSaveConfirm = true
        }
    }

    private func resetDefaultDomain() {
        HapticEngine.impact(.medium)
        store.resetDefaultDomain()
        extensionInput = "la"
        Task { await testConnection(url: JavHDzService.defaultBaseURL) }
        alertTitle = "Hoàn tất"
        alertMessage = "Đã khôi phục về tên miền mặc định:\n\(JavHDzService.defaultBaseURL)"
        showInfoAlert = true
    }
}

// MARK: - Apple Settings Style Rounded-Square Icon Badge

private struct SettingsIconBadge: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
