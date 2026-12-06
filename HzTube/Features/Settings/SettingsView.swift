import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store

    @State private var clearTarget: ClearDataTarget?

    private enum ClearDataTarget: Identifiable {
        case continueWatching
        case history
        case favorites

        var id: Self { self }

        var title: String {
            switch self {
            case .continueWatching: return "Xóa danh sách tiếp tục xem"
            case .history: return "Xóa lịch sử đã xem"
            case .favorites: return "Xóa danh sách yêu thích"
            }
        }
    }

    private var serverSubtitle: String {
        if let ping = store.lastPingResult {
            return ping.success
                ? "\(store.currentDomainHost) · \(ping.latencyMs)ms"
                : "\(store.currentDomainHost) · Mất kết nối"
        }
        return "\(store.currentDomainHost) · Chạm để kiểm tra"
    }

    private var serverDotColor: Color {
        guard let ping = store.lastPingResult else { return store.accentColor }
        return ping.success ? AppDesign.successGreen : AppDesign.dangerRed
    }

    var body: some View {
        NavigationStack {
            List {
                // 1) Apple ID-Style Server & Status Hero Row
                Section {
                    NavigationLink {
                        ServerSettingsView()
                    } label: {
                        HStack(spacing: 14) {
                            ZStack(alignment: .bottomTrailing) {
                                Image(systemName: "play.tv.fill")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundStyle(Color.white)
                                    .frame(width: 56, height: 56)
                                    .background(
                                        LinearGradient(
                                            colors: [store.theme.primary, store.theme.secondary],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    )

                                Circle()
                                    .fill(serverDotColor)
                                    .frame(width: 14, height: 14)
                                    .overlay(
                                        Circle()
                                            .stroke(Color(uiColor: .secondarySystemGroupedBackground), lineWidth: 2.5)
                                    )
                                    .offset(x: 3, y: 3)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text("HzTube")
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(serverSubtitle)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                // 2) Appearance Section (Apple Settings Squircle Icons + Sub-Screen)
                Section("Giao diện") {
                    NavigationLink {
                        CinemaThemePickerView()
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBadge(systemName: "paintpalette.fill", color: .purple)
                            Text("Chủ đề màu")
                            Spacer()
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [store.theme.primary, store.theme.secondary],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 12, height: 12)
                                Text(store.theme.name)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        SettingsIconBadge(systemName: "circle.lefthalf.filled", color: .indigo)
                        Picker(
                            "Hiển thị",
                            selection: Binding(
                                get: { store.appearanceMode },
                                set: { store.setAppearanceMode($0) }
                            )
                        ) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                    }
                }

                // 3) Server & Domain Sub-Screen
                Section("Máy chủ") {
                    NavigationLink {
                        ServerSettingsView()
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBadge(systemName: "server.rack", color: .blue)
                            Text("Tên miền & Dò tìm")
                            Spacer()
                            Text(".\(store.currentDomainExtension)")
                                .font(.system(.subheadline, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                // 4) Privacy & Haptics
                Section("Bảo mật & Phản hồi") {
                    Toggle(
                        isOn: Binding(
                            get: { store.privacyProtection },
                            set: { store.setPrivacyProtection($0) }
                        )
                    ) {
                        HStack(spacing: 12) {
                            SettingsIconBadge(systemName: "checkmark.shield.fill", color: .green)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Bảo vệ đa nhiệm")
                                Text("Che mờ khi chuyển ứng dụng")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Toggle(
                        isOn: Binding(
                            get: { store.isIncognito },
                            set: { store.setIncognito($0) }
                        )
                    ) {
                        HStack(spacing: 12) {
                            SettingsIconBadge(systemName: "eye.slash.fill", color: AppDesign.incognitoPurple)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Chế độ ẩn danh")
                                Text("Không lưu lịch sử & tiến độ xem")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tint(AppDesign.incognitoPurple)

                    Toggle(
                        isOn: Binding(
                            get: { store.hapticsEnabled },
                            set: { store.setHapticsEnabled($0) }
                        )
                    ) {
                        HStack(spacing: 12) {
                            SettingsIconBadge(systemName: "waveform", color: .orange)
                            Text("Phản hồi Haptic")
                        }
                    }
                }

                // 5) Storage & Data Management
                Section {
                    Button(role: .destructive) {
                        HapticEngine.notification(.warning)
                        clearTarget = .continueWatching
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBadge(systemName: "play.circle.fill", color: .orange)
                            Text("Xóa tiếp tục xem")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(store.continueWatching.count)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button(role: .destructive) {
                        HapticEngine.notification(.warning)
                        clearTarget = .history
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBadge(systemName: "clock.fill", color: AppDesign.dangerRed)
                            Text("Xóa lịch sử xem")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(store.history.count)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    Button(role: .destructive) {
                        HapticEngine.notification(.warning)
                        clearTarget = .favorites
                    } label: {
                        HStack(spacing: 12) {
                            SettingsIconBadge(systemName: "heart.fill", color: AppDesign.heartPink)
                            Text("Xóa danh sách yêu thích")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(store.favorites.count)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Dữ liệu & Bộ nhớ")
                } footer: {
                    Text("HzTube · Swift Native iOS 26")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 10)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(CinemaAmbientBackground(theme: store.theme, style: .grouped))
            .scrollEdgeEffectStyle(.soft, for: .all)
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.large)
            .task {
                if store.lastPingResult == nil {
                    store.lastPingResult = await JavHDzService.shared.checkDomain(store.currentBaseURL)
                }
            }
            .alert(
                clearTarget?.title ?? "",
                isPresented: Binding(
                    get: { clearTarget != nil },
                    set: { if !$0 { clearTarget = nil } }
                )
            ) {
                Button("Hủy", role: .cancel) { clearTarget = nil }
                Button("Xóa tất cả", role: .destructive) {
                    guard let target = clearTarget else { return }
                    switch target {
                    case .continueWatching: store.clearContinueWatching()
                    case .history: store.clearHistory()
                    case .favorites: store.clearFavorites()
                    }
                    clearTarget = nil
                }
            } message: {
                Text("Thao tác này không thể hoàn tác. Bạn có chắc muốn xóa không?")
            }
        }
    }
}

// MARK: - Sub-Screen 1: Curated Cinema Theme Picker (LoL Tracker RegionThemePickerView Style)

private struct CinemaThemePickerView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        List {
            Section {
                ForEach(CinemaTheme.all) { item in
                    let selected = item.id == store.themeId
                    Button {
                        withAnimation(.snappy) {
                            store.setThemeId(item.id)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [item.primary, item.secondary],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 28, height: 28)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.body)
                                    .foregroundStyle(.primary)
                                Text(item.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(item.primary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("Màu nền MeshGradient và sắc nhấn Liquid Glass trên toàn ứng dụng sẽ tự động thay đổi theo chủ đề đã chọn.")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(CinemaAmbientBackground(theme: store.theme, style: .grouped))
        .scrollEdgeEffectStyle(.soft, for: .all)
        .navigationTitle("Chủ đề màu")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Sub-Screen 2: Server & Smart Auto-Detect Settings

private struct ServerSettingsView: View {
    @Environment(AppStore.self) private var store

    @State private var extensionInput = ""
    @State private var isChecking = false
    @State private var isAutoDetecting = false
    @State private var detectedDomains: [DetectedDomain] = []

    @State private var pendingOfflineDomain: String?
    @State private var pendingOfflineExt: String?
    @State private var pendingOfflineError: String?
    @State private var showOfflineSaveConfirm = false

    private let suggestedExtensions = ["la", "net", "vip", "com", "today", "tv"]

    private var statusColor: Color {
        if isChecking { return .secondary }
        guard let ping = store.lastPingResult else { return .secondary }
        return ping.success ? AppDesign.successGreen : AppDesign.dangerRed
    }

    private var statusText: String {
        if isChecking { return "Đang kiểm tra kết nối…" }
        guard let ping = store.lastPingResult else { return "Chưa kiểm tra" }
        return ping.success ? "Hoạt động tốt (\(ping.latencyMs)ms)" : "Mất kết nối (\(ping.error ?? "Lỗi"))"
    }

    var body: some View {
        Form {
            // Active Status
            Section("Tên miền đang kích hoạt") {
                HStack(spacing: 12) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.currentBaseURL)
                            .font(.body.weight(.semibold))
                        Text(statusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if isChecking {
                        ProgressView()
                    }
                }

                Button {
                    Task { await testConnection(store.currentBaseURL) }
                } label: {
                    Label("Kiểm tra kết nối ngay", systemImage: "arrow.clockwise")
                }
                .disabled(isChecking)
            }

            // Smart Auto-Detect
            Section {
                Button {
                    Task { await runAutoDetect() }
                } label: {
                    HStack {
                        Label(
                            isAutoDetecting ? "Đang tra cứu & đo tốc độ…" : "Dò tìm máy chủ nhanh nhất",
                            systemImage: "sparkles"
                        )
                        Spacer()
                        if isAutoDetecting {
                            ProgressView()
                        }
                    }
                }
                .disabled(isAutoDetecting)

                if !detectedDomains.isEmpty {
                    ForEach(detectedDomains) { item in
                        let isActive = store.currentBaseURL.lowercased() == item.url.lowercased()
                        Button {
                            HapticEngine.selection()
                            store.applyCustomDomain(item.url)
                            extensionInput = item.extensionName
                            Task { await testConnection(item.url) }
                        } label: {
                            HStack {
                                Circle()
                                    .fill(item.latencyMs < 1000 ? AppDesign.successGreen : AppDesign.warningYellow)
                                    .frame(width: 8, height: 8)
                                Text(item.url)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text("\(item.latencyMs)ms")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                if isActive {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(store.accentColor)
                                }
                            }
                        }
                    }
                }
            } header: {
                Text("Tự động dò tìm thông minh")
            } footer: {
                Text("Tự động tra cứu Google & Bing kết hợp đo độ trễ song song để chọn tên miền phản hồi nhanh nhất.")
            }

            // Manual Extension
            Section {
                HStack(spacing: 4) {
                    Text("https://javhdz.")
                        .font(.system(.subheadline, design: .monospaced))
                        .foregroundStyle(.secondary)
                    TextField("la, net, vip", text: $extensionInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                        .onChange(of: extensionInput) { _, val in
                            let clean = val
                                .replacingOccurrences(of: #"^[./]+"#, with: "", options: .regularExpression)
                                .lowercased()
                            if clean != val { extensionInput = clean }
                        }
                }

                FlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(suggestedExtensions, id: \.self) { ext in
                        let active = extensionInput.lowercased() == ext
                        Button {
                            HapticEngine.selection()
                            extensionInput = ext
                            Task { await applyExtension(ext) }
                        } label: {
                            Text(".\(ext)")
                                .font(.system(.caption, design: .monospaced, weight: active ? .bold : .medium))
                                .foregroundStyle(active ? Color.white : Color.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    active ? store.accentColor : Color(uiColor: .tertiarySystemFill),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)

                Button {
                    Task { await applyExtension(extensionInput) }
                } label: {
                    Text("Áp dụng đuôi tên miền")
                        .fontWeight(.semibold)
                }
                .disabled(isChecking)

                Button("Khôi phục mặc định (.la)") {
                    resetDefaultDomain()
                }
                .foregroundStyle(.secondary)
            } header: {
                Text("Đổi đuôi thủ công")
            }
        }
        .scrollContentBackground(.hidden)
        .background(CinemaAmbientBackground(theme: store.theme, style: .grouped))
        .scrollEdgeEffectStyle(.soft, for: .all)
        .navigationTitle("Máy chủ & Tên miền")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            extensionInput = store.currentDomainExtension
        }
        .alert("Cảnh báo kết nối", isPresented: $showOfflineSaveConfirm) {
            Button("Hủy", role: .cancel) {}
            Button("Vẫn lưu", role: .destructive) {
                if let domain = pendingOfflineDomain, let ext = pendingOfflineExt {
                    store.applyCustomDomain(domain)
                    extensionInput = ext
                    store.lastPingResult = DomainCheckResult(success: false, latencyMs: 0, error: pendingOfflineError)
                    store.showToast("Đã lưu \(domain)", icon: "exclamationmark.triangle.fill", tone: .warning)
                }
            }
        } message: {
            Text("Không thể kết nối đến \(pendingOfflineDomain ?? "") (\(pendingOfflineError ?? "Timeout")). Bạn có muốn vẫn lưu không?")
        }
    }

    private func testConnection(_ url: String) async {
        isChecking = true
        HapticEngine.impact(.light)
        let res = await JavHDzService.shared.checkDomain(url)
        store.lastPingResult = res
        isChecking = false
        HapticEngine.notification(res.success ? .success : .error)
        store.showToast(
            res.success ? "Kết nối ổn định (\(res.latencyMs)ms)" : "Mất kết nối (\(res.error ?? "Lỗi"))",
            icon: res.success ? "checkmark.circle.fill" : "wifi.exclamationmark",
            tone: res.success ? .success : .warning
        )
    }

    private func runAutoDetect() async {
        isAutoDetecting = true
        HapticEngine.impact(.medium)
        let res = await JavHDzService.shared.smartAutoDetectDomain()
        isAutoDetecting = false

        if let best = res.best {
            detectedDomains = res.allWorking
            store.applyCustomDomain(best.url)
            extensionInput = best.extensionName
            store.lastPingResult = DomainCheckResult(success: true, latencyMs: best.latencyMs, error: nil)
            HapticEngine.notification(.success)
            store.showToast("Đã chọn \(best.url) (\(best.latencyMs)ms)", icon: "sparkles", tone: .success)
        } else {
            HapticEngine.notification(.error)
            store.showToast(res.error ?? "Không tìm thấy máy chủ phản hồi", icon: "wifi.exclamationmark", tone: .warning)
        }
    }

    private func applyExtension(_ raw: String) async {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"^[./]+"#, with: "", options: .regularExpression)
            .lowercased()
        guard !cleaned.isEmpty else {
            store.showToast("Vui lòng nhập đuôi tên miền (vd: la, net, vip)", icon: "exclamationmark.circle", tone: .warning)
            return
        }

        let newDomain = "https://javhdz.\(cleaned)"
        isChecking = true
        HapticEngine.impact(.light)
        let res = await JavHDzService.shared.checkDomain(newDomain)
        isChecking = false

        if res.success {
            store.applyCustomDomain(newDomain)
            extensionInput = cleaned
            store.lastPingResult = res
            HapticEngine.notification(.success)
            store.showToast("Đã kích hoạt \(newDomain) (\(res.latencyMs)ms)", icon: "checkmark.circle.fill", tone: .success)
        } else {
            HapticEngine.notification(.warning)
            pendingOfflineDomain = newDomain
            pendingOfflineExt = cleaned
            pendingOfflineError = res.error
            showOfflineSaveConfirm = true
        }
    }

    private func resetDefaultDomain() {
        HapticEngine.impact(.medium)
        store.resetDefaultDomain()
        extensionInput = "la"
        Task { await testConnection(JavHDzService.defaultBaseURL) }
    }
}
