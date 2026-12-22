import Foundation
import Combine
import ServiceManagement

@MainActor
final class UsageService: ObservableObject {
    @Published var usages: [AIProvider: ProviderUsage] = [:]
    @Published var enabledProviders: Set<AIProvider> {
        didSet {
            saveEnabledProviders()
            Task { await refresh() }
        }
    }
    @Published var isRefreshing = false
    @Published var lastUpdated: Date? = nil
    @Published var refreshInterval: RefreshInterval = .oneMinute {
        didSet {
            if !UserDefaults.standard.bool(forKey: launchAtLoginConfiguredKey) {
            UserDefaults.standard.set(true, forKey: launchAtLoginConfiguredKey)
            try? SMAppService.mainApp.register()
        }
        self.launchAtLogin = (SMAppService.mainApp.status == .enabled)

        restartTimer()
        }
    }
    @Published var launchAtLogin: Bool = true

    private var timer: Timer?
    private let enabledProvidersKey = "UsageMonitor.enabledProviders"
    private let launchAtLoginConfiguredKey = "UsageMonitor.launchAtLoginConfigured"

    init() {
        if let saved = UserDefaults.standard.stringArray(forKey: "UsageMonitor.enabledProviders") {
            let decoded = Set(saved.compactMap(AIProvider.init(rawValue:)))
            self.enabledProviders = decoded.isEmpty ? Set(AIProvider.allCases) : decoded
        } else {
            self.enabledProviders = Set(AIProvider.allCases)
        }

        if !UserDefaults.standard.bool(forKey: launchAtLoginConfiguredKey) {
            UserDefaults.standard.set(true, forKey: launchAtLoginConfiguredKey)
            try? SMAppService.mainApp.register()
        }
        self.launchAtLogin = (SMAppService.mainApp.status == .enabled)

        restartTimer()
        Task {
            await refresh()
        }
    }

    deinit {
        timer?.invalidate()
    }

    var visibleUsages: [ProviderUsage] {
        AIProvider.allCases.compactMap { provider in
            guard enabledProviders.contains(provider),
                  let usage = usages[provider],
                  usage.hasData else {
                return nil
            }
            return usage
        }
    }

    func toggleProvider(_ provider: AIProvider) {
        if enabledProviders.contains(provider) {
            enabledProviders.remove(provider)
        } else {
            enabledProviders.insert(provider)
        }
    }

    func selectAllProviders() {
        enabledProviders = Set(AIProvider.allCases)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        } catch {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let targets = AIProvider.allCases.filter { enabledProviders.contains($0) }
        var updated: [AIProvider: ProviderUsage] = [:]

        await withTaskGroup(of: (AIProvider, ProviderUsage).self) { group in
            for provider in targets {
                group.addTask {
                    let result = await self.runCLI(executableName: provider.executableName, arguments: provider.arguments)
                    switch result {
                    case .success(let output):
                        return (provider, UsageParser.parse(provider: provider, output: output))
                    case .failure(let error):
                        return (provider, ProviderUsage(provider: provider, errorMessage: error.localizedDescription))
                    }
                }
            }

            for await (provider, usage) in group {
                updated[provider] = usage
            }
        }

        usages = updated
        lastUpdated = Date()
    }

    private func saveEnabledProviders() {
        let raw = enabledProviders.map(\.rawValue)
        UserDefaults.standard.set(raw, forKey: enabledProvidersKey)
    }

    private func restartTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: TimeInterval(refreshInterval.rawValue), repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refresh()
            }
        }
    }

    private nonisolated func runCLI(executableName: String, arguments: [String]) async -> Result<String, Error> {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                let pipe = Pipe()
                let errorPipe = Pipe()

                let homeDir = FileManager.default.homeDirectoryForCurrentUser.path
                let candidatePaths = [
                    "\(homeDir)/.local/bin/\(executableName)",
                    "\(homeDir)/.opencode/bin/\(executableName)",
                    "/opt/homebrew/bin/\(executableName)",
                    "/usr/local/bin/\(executableName)"
                ]

                guard let execPath = candidatePaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
                    let err = NSError(
                        domain: "UsageMonitor",
                        code: 404,
                        userInfo: [NSLocalizedDescriptionKey: "\(executableName) 실행 파일을 찾을 수 없습니다."]
                    )
                    continuation.resume(returning: .failure(err))
                    return
                }

                process.executableURL = URL(fileURLWithPath: execPath)
                process.arguments = arguments

                var env = ProcessInfo.processInfo.environment
                let extraPath = "\(homeDir)/.local/bin:/opt/homebrew/bin:/usr/local/bin"
                env["PATH"] = extraPath + ":" + (env["PATH"] ?? "/usr/bin:/bin")
                process.environment = env

                process.standardOutput = pipe
                process.standardError = errorPipe

                do {
                    try process.run()
                    process.waitUntilExit()

                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    let output = String(data: data, encoding: .utf8) ?? ""

                    if process.terminationStatus == 0 {
                        continuation.resume(returning: .success(output))
                    } else {
                        let errData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                        let errStr = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "실행 오류"
                        let err = NSError(
                            domain: "UsageMonitor",
                            code: Int(process.terminationStatus),
                            userInfo: [NSLocalizedDescriptionKey: errStr.isEmpty ? "종료 코드 \(process.terminationStatus)" : errStr]
                        )
                        continuation.resume(returning: .failure(err))
                    }
                } catch {
                    continuation.resume(returning: .failure(error))
                }
            }
        }
    }
}
