import SwiftUI

struct MenuBarView: View {
    @ObservedObject var service: UsageService
    @State private var showSettings = false
    @State private var showAllProviders = false

    private let maxCollapsedCount = 4
    private let gridColumns = [
        GridItem(.flexible(), spacing: 12, alignment: .top),
        GridItem(.flexible(), spacing: 12, alignment: .top)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection

            if showSettings {
                settingsSection
            }

            let visible = service.visibleUsages
            if visible.isEmpty {
                emptyStateView
            } else {
                let displayed = showAllProviders ? visible : Array(visible.prefix(maxCollapsedCount))
                LazyVGrid(columns: gridColumns, spacing: 12) {
                    ForEach(displayed) { usage in
                        providerCard(usage)
                    }
                }

                if visible.count > maxCollapsedCount {
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            showAllProviders.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Spacer()
                            Text(showAllProviders ? "접기" : "더보기 (+\(visible.count - maxCollapsedCount)개)")
                                .font(.caption.weight(.medium))
                            Image(systemName: showAllProviders ? "chevron.up" : "chevron.down")
                                .font(.caption2)
                            Spacer()
                        }
                        .padding(.vertical, 6)
                        .background(Color(nsColor: .controlBackgroundColor))
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()
            footerSection
        }
        .padding(16)
        .frame(width: 520)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var headerSection: some View {
        HStack(spacing: 10) {
            headerLogoImage
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 18, height: 18)
                .foregroundStyle(.primary)
            Text("CLI 사용량 모니터")
                .font(.headline)
            Spacer()
            if service.isRefreshing {
                ProgressView()
                    .controlSize(.small)
            }
            Toggle(isOn: Binding(
                get: { service.launchAtLogin },
                set: { service.setLaunchAtLogin($0) }
            )) {
                Text("자동실행")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .tint(Color.accentColor)
            .help("노트북 재부팅(로그인) 시 자동 실행")

            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    showSettings.toggle()
                }
            } label: {
                Image(systemName: showSettings ? "gearshape.fill" : "gearshape")
                    .foregroundStyle(showSettings ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.borderless)
            .help("표시할 CLI 업체 설정")

            Button {
                Task { await service.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("지금 새로고침")
            .disabled(service.isRefreshing)
        }
    }

    private var headerLogoImage: Image {
        if let url = Bundle.main.url(forResource: "LogoMark", withExtension: "png"),
           let nsImage = NSImage(contentsOf: url) {
            nsImage.isTemplate = true
            return Image(nsImage: nsImage)
        }
        return Image(systemName: "circle.dashed")
    }

    private var emptyStateView: some View {
        VStack(spacing: 6) {
            Image(systemName: service.isRefreshing ? "arrow.triangle.2.circlepath" : "tray")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(service.isRefreshing ? "데이터를 불러오는 중..." : "표시안됨")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 0.5)
        )
    }

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("표시할 업체 선택")
                    .font(.caption.bold())
                    .foregroundStyle(.primary)
                Spacer()
                Button("전체 선택") {
                    service.selectAllProviders()
                }
                .buttonStyle(.borderless)
                .font(.caption2)
            }

            LazyVGrid(columns: gridColumns, alignment: .leading, spacing: 6) {
                ForEach(AIProvider.allCases) { provider in
                    Toggle(isOn: Binding(
                        get: { service.enabledProviders.contains(provider) },
                        set: { _ in service.toggleProvider(provider) }
                    )) {
                        Label(provider.displayName, systemImage: provider.sfSymbol)
                            .font(.caption)
                            .foregroundStyle(.primary)
                    }
                    .toggleStyle(.checkbox)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 0.5)
        )
    }

    private func providerCard(_ usage: ProviderUsage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: usage.provider.sfSymbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Text(usage.provider.displayName)
                    .font(.subheadline.bold())
                    .foregroundStyle(.primary)
                Spacer()
            }

            ForEach(usage.items) { item in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(item.title)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if item.isDisabled {
                            Text("비활성")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else if let remainingRaw = item.remainingPercent {
                            let remaining = min(max(remainingRaw, 0), 100)
                            let used = max(0, 100 - remaining)
                            Text("남은양 \(remaining)%")
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(colorForUsed(used))
                        }
                    }

                    if !item.isDisabled, let remainingRaw = item.remainingPercent {
                        let remaining = min(max(remainingRaw, 0), 100)
                        let used = max(0, 100 - remaining)
                        usageProgressBar(used: used)

                        HStack {
                            Text("사용량 \(used)%")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Spacer()
                            if !item.resetText.isEmpty {
                                Text("리셋: \(item.resetText)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    } else if !item.resetText.isEmpty {
                        HStack {
                            Spacer()
                            Text("리셋: \(item.resetText)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 0.5)
        )
    }

    private func usageProgressBar(used: Int) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.10))
                Capsule()
                    .fill(colorForUsed(used))
                    .frame(width: max(0, geo.size.width * CGFloat(used) / 100.0))
            }
        }
        .frame(height: 6)
    }

    private var footerSection: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Text("주기")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("", selection: $service.refreshInterval) {
                    ForEach(RefreshInterval.allCases) { interval in
                        Text(interval.label).tag(interval)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 140)
            }

            Spacer()

            if let lastUpdated = service.lastUpdated {
                Text("갱신 \(formattedTime(lastUpdated))")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Button("종료") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .font(.caption)
        }
    }

    private func colorForUsed(_ percent: Int) -> Color {
        if percent >= 85 { return Color(red: 0.94, green: 0.27, blue: 0.27) }
        if percent >= 60 { return Color(red: 0.96, green: 0.62, blue: 0.04) }
        return Color(red: 0.23, green: 0.51, blue: 0.96)
    }

    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}
