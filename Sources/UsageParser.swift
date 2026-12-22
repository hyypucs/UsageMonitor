import Foundation

enum UsageParser {
    static func parse(provider: AIProvider, output: String) -> ProviderUsage {
        switch provider {
        case .claude:
            return parseClaude(output)
        case .agy:
            return parseAgy(output)
        case .codex, .gemini, .copilot, .qwen, .opencode, .glm, .deepseek, .kimi:
            return parseGeneric(provider: provider, output: output)
        }
    }

    static func parseClaude(_ output: String) -> ProviderUsage {
        var result = ProviderUsage(provider: .claude)
        let lines = output.components(separatedBy: .newlines)

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("Current ") else { continue }
            guard let colonIndex = trimmed.firstIndex(of: ":") else { continue }

            let title = String(trimmed[..<colonIndex]).trimmingCharacters(in: .whitespaces)
            let rest = String(trimmed[trimmed.index(after: colonIndex)...]).trimmingCharacters(in: .whitespaces)
            let parts = rest.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
            guard let percentPart = parts.first else { continue }

            let used = extractPercent(from: percentPart) ?? 0
            let remaining = max(0, 100 - min(max(used, 0), 100))

            var detailParts: [String] = []
            var resetText = ""
            for part in parts.dropFirst() {
                if part.lowercased().hasPrefix("resets ") {
                    resetText = String(part.dropFirst("resets ".count))
                } else {
                    detailParts.append(part)
                }
            }

            let simplifiedTitle = simplifyClaudeTitle(title)
            if result.primaryRemainingPercent == nil &&
                (simplifiedTitle.contains("세션") || title.localizedCaseInsensitiveContains("session")) {
                result.primaryRemainingPercent = remaining
            }

            result.items.append(
                UsageMetricItem(
                    title: simplifiedTitle,
                    remainingPercent: remaining,
                    isDisabled: false,
                    detail: detailParts.joined(separator: " · "),
                    resetText: resetText
                )
            )
        }

        if result.items.isEmpty && !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.errorMessage = "사용량 형식을 파싱할 수 없습니다."
        }
        return result
    }

    static func parseAgy(_ output: String) -> ProviderUsage {
        var result = ProviderUsage(provider: .agy)
        let lines = output.components(separatedBy: .newlines)
        let isoFormatter = ISO8601DateFormatter()
        let outFormatter = DateFormatter()
        outFormatter.locale = Locale(identifier: "ko_KR")
        outFormatter.dateFormat = "M/d HH:mm"

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }

            let cols = trimmed.components(separatedBy: "\t")
            guard cols.count >= 3 else { continue }

            let modelGroup = cols[0].trimmingCharacters(in: .whitespaces)
            let limitType = cols[1].trimmingCharacters(in: .whitespaces)
            let valueStr = cols[2].trimmingCharacters(in: .whitespaces)
            let resetStr = cols.count >= 4 ? cols[3].trimmingCharacters(in: .whitespaces) : ""

            let isDisabled = valueStr.lowercased() == "disabled"
            let remaining = isDisabled ? nil : extractPercent(from: valueStr).map { min(max($0, 0), 100) }
            let resetText = resetStr.isEmpty ? "" : (isoFormatter.date(from: resetStr).map { outFormatter.string(from: $0) } ?? "")

            let shortLimit: String
            if limitType.localizedCaseInsensitiveContains("Five Hour") {
                shortLimit = "5시간"
            } else if limitType.localizedCaseInsensitiveContains("Weekly") {
                shortLimit = "주간"
            } else {
                shortLimit = limitType
            }

            if result.primaryRemainingPercent == nil &&
                modelGroup.localizedCaseInsensitiveContains("Gemini") &&
                limitType.localizedCaseInsensitiveContains("Five Hour") {
                result.primaryRemainingPercent = remaining
            }

            result.items.append(
                UsageMetricItem(
                    title: "\(modelGroup) · \(shortLimit)",
                    remainingPercent: remaining,
                    isDisabled: isDisabled,
                    detail: "",
                    resetText: resetText
                )
            )
        }

        if result.items.isEmpty && !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.errorMessage = "사용량 형식을 파싱할 수 없습니다."
        }
        return result
    }

    static func parseGeneric(provider: AIProvider, output: String) -> ProviderUsage {
        var result = ProviderUsage(provider: provider)
        let lines = output.components(separatedBy: .newlines)

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, trimmed.contains("%") else { continue }
            guard let percentRange = trimmed.range(of: #"\d+%"#, options: .regularExpression) else { continue }
            let pctStr = String(trimmed[percentRange].dropLast())
            guard let pct = Int(pctStr) else { continue }

            let isUsed = trimmed.localizedCaseInsensitiveContains("used")
            let remaining = isUsed ? max(0, 100 - min(max(pct, 0), 100)) : min(max(pct, 0), 100)

            if result.primaryRemainingPercent == nil {
                result.primaryRemainingPercent = remaining
            }

            result.items.append(
                UsageMetricItem(
                    title: provider.displayName,
                    remainingPercent: remaining,
                    isDisabled: false,
                    detail: "",
                    resetText: ""
                )
            )
        }

        if result.items.isEmpty && !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.errorMessage = "사용량 형식을 파싱할 수 없습니다."
        }
        return result
    }

    private static func extractPercent(from text: String) -> Int? {
        let digits = text.prefix(while: { $0.isNumber })
        return Int(digits)
    }

    private static func simplifyClaudeTitle(_ title: String) -> String {
        if title.localizedCaseInsensitiveContains("session") {
            return "현재 세션 (5시간)"
        } else if title.localizedCaseInsensitiveContains("all models") {
            return "주간 (전체 모델)"
        } else if let openParen = title.firstIndex(of: "("),
                  let closeParen = title.firstIndex(of: ")") {
            let inner = String(title[title.index(after: openParen)..<closeParen])
            return "주간 (\(inner))"
        }
        return title
    }
}
