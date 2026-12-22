import Foundation

enum RefreshInterval: Int, CaseIterable, Identifiable {
    case thirtySeconds = 30
    case oneMinute = 60
    case fiveMinutes = 300

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .thirtySeconds: return "30초"
        case .oneMinute: return "1분"
        case .fiveMinutes: return "5분"
        }
    }
}

enum AIProvider: String, CaseIterable, Identifiable, Codable {
    case claude
    case agy
    case codex
    case gemini
    case copilot
    case qwen
    case opencode
    case glm
    case deepseek
    case kimi

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .claude: return "Claude Code"
        case .agy: return "AGY CLI"
        case .codex: return "ChatGPT (Codex)"
        case .gemini: return "Gemini CLI"
        case .copilot: return "GitHub Copilot"
        case .qwen: return "Qwen CLI"
        case .opencode: return "OpenCode CLI"
        case .glm: return "GLM CLI"
        case .deepseek: return "DeepSeek CLI"
        case .kimi: return "Kimi CLI"
        }
    }

    var shortFallback: String {
        switch self {
        case .claude: return "C"
        case .agy: return "A"
        case .codex: return "G"
        case .gemini: return "Ge"
        case .copilot: return "Cp"
        case .qwen: return "Qw"
        case .opencode: return "Oc"
        case .glm: return "Gl"
        case .deepseek: return "Ds"
        case .kimi: return "Km"
        }
    }

    var sfSymbol: String {
        switch self {
        case .claude: return "c.circle.fill"
        case .agy: return "sparkles"
        case .codex: return "bolt.circle.fill"
        case .gemini: return "diamond.fill"
        case .copilot: return "chevron.left.forwardslash.chevron.right"
        case .qwen: return "q.circle.fill"
        case .opencode: return "terminal.fill"
        case .glm: return "g.circle.fill"
        case .deepseek: return "d.circle.fill"
        case .kimi: return "k.circle.fill"
        }
    }

    var executableName: String {
        switch self {
        case .claude: return "claude"
        case .agy: return "agy"
        case .codex: return "codex"
        case .gemini: return "gemini"
        case .copilot: return "gh"
        case .qwen: return "qwen"
        case .opencode: return "opencode"
        case .glm: return "glm"
        case .deepseek: return "deepseek"
        case .kimi: return "kimi"
        }
    }

    var arguments: [String] {
        switch self {
        case .claude: return ["-p", "/usage"]
        case .agy: return ["-p", "/usage"]
        case .codex: return ["exec", "/usage"]
        case .gemini: return ["-p", "/usage"]
        case .copilot: return ["copilot", "usage"]
        case .qwen: return ["-p", "/usage"]
        case .opencode: return ["usage"]
        case .glm: return ["-p", "/usage"]
        case .deepseek: return ["-p", "/usage"]
        case .kimi: return ["-p", "/usage"]
        }
    }
}

struct UsageMetricItem: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let remainingPercent: Int?
    let isDisabled: Bool
    let detail: String
    let resetText: String
}

struct ProviderUsage: Identifiable, Equatable {
    let provider: AIProvider
    var items: [UsageMetricItem] = []
    var primaryRemainingPercent: Int? = nil
    var errorMessage: String? = nil

    var id: String { provider.rawValue }
    var hasData: Bool { !items.isEmpty }
}
