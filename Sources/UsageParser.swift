import Foundation

enum UsageParser {
    private enum PeriodRank: Int, Comparable {
        case fiveHour = 0
        case daily = 1
        case weekly = 2
        case monthly = 3
        case other = 4

        static func < (lhs: PeriodRank, rhs: PeriodRank) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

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
                    let rawReset = String(part.dropFirst("resets ".count))
                    resetText = formatResetText(rawReset)
                } else {
                    detailParts.append(part)
                }
            }

            result.items.append(
                UsageMetricItem(
                    title: normalizePeriodTitle(title, fallback: title),
                    remainingPercent: remaining,
                    isDisabled: false,
                    detail: detailParts.joined(separator: " · "),
                    resetText: resetText
                )
            )
        }

        finalize(&result)
        if result.items.isEmpty && !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.errorMessage = "사용량 형식을 파싱할 수 없습니다."
        }
        return result
    }

    static func parseAgy(_ output: String) -> ProviderUsage {
        var result = ProviderUsage(provider: .agy)
        let lines = output.components(separatedBy: .newlines)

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
            let resetText = formatResetText(resetStr)
            let shortLimit = normalizeShortPeriod(limitType)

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

        finalize(&result)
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

            if trimmed.contains("\t") {
                let cols = trimmed.components(separatedBy: "\t").map { $0.trimmingCharacters(in: .whitespaces) }
                if cols.count >= 3, let pct = extractPercent(from: cols[2]) {
                    let isUsed = cols[1].localizedCaseInsensitiveContains("used") || cols[2].localizedCaseInsensitiveContains("used")
                    let clamped = min(max(pct, 0), 100)
                    let remaining = isUsed ? max(0, 100 - clamped) : clamped
                    let shortLimit = normalizeShortPeriod(cols[1])
                    let resetText = cols.count >= 4 ? formatResetText(cols[3]) : ""

                    result.items.append(
                        UsageMetricItem(
                            title: cols[0].isEmpty ? shortLimit : "\(cols[0]) · \(shortLimit)",
                            remainingPercent: remaining,
                            isDisabled: false,
                            detail: "",
                            resetText: resetText
                        )
                    )
                    continue
                }
            }

            guard let percentRange = trimmed.range(of: #"\d+%"#, options: .regularExpression) else { continue }
            let pctStr = String(trimmed[percentRange].dropLast())
            guard let pct = Int(pctStr) else { continue }

            let isUsed = trimmed.localizedCaseInsensitiveContains("used")
            let clamped = min(max(pct, 0), 100)
            let remaining = isUsed ? max(0, 100 - clamped) : clamped

            let title = extractGenericTitle(from: trimmed, percentRange: percentRange, fallback: provider.displayName)
            let resetText = extractResetFromLine(trimmed)

            result.items.append(
                UsageMetricItem(
                    title: title,
                    remainingPercent: remaining,
                    isDisabled: false,
                    detail: "",
                    resetText: resetText
                )
            )
        }

        finalize(&result)
        if result.items.isEmpty && !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.errorMessage = "사용량 형식을 파싱할 수 없습니다."
        }
        return result
    }

    private static func finalize(_ result: inout ProviderUsage) {
        result.items = sortItemsByGroupAndPeriod(result.items)
        result.primaryRemainingPercent = selectPrimaryRemainingPercent(from: result.items)
    }

    private static func sortItemsByGroupAndPeriod(_ items: [UsageMetricItem]) -> [UsageMetricItem] {
        guard items.count > 1 else { return items }

        var groupOrder: [String] = []
        var grouped: [String: [(index: Int, item: UsageMetricItem)]] = [:]

        for (index, item) in items.enumerated() {
            let group = groupKey(for: item.title)
            if grouped[group] == nil {
                groupOrder.append(group)
                grouped[group] = []
            }
            grouped[group]?.append((index, item))
        }

        var sorted: [UsageMetricItem] = []
        sorted.reserveCapacity(items.count)

        for group in groupOrder {
            guard let entries = grouped[group] else { continue }
            let sortedEntries = entries.sorted { lhs, rhs in
                let lhsRank = periodRank(for: lhs.item.title)
                let rhsRank = periodRank(for: rhs.item.title)
                if lhsRank != rhsRank {
                    return lhsRank < rhsRank
                }
                let lhsSub = subRank(for: lhs.item.title)
                let rhsSub = subRank(for: rhs.item.title)
                if lhsSub != rhsSub {
                    return lhsSub < rhsSub
                }
                return lhs.index < rhs.index
            }
            sorted.append(contentsOf: sortedEntries.map(\.item))
        }

        return sorted
    }

    private static func selectPrimaryRemainingPercent(from items: [UsageMetricItem]) -> Int? {
        if let fiveHourItem = items.first(where: {
            !$0.isDisabled && $0.remainingPercent != nil && periodRank(for: $0.title) == .fiveHour
        }) {
            return fiveHourItem.remainingPercent
        }
        return items.first(where: { !$0.isDisabled && $0.remainingPercent != nil })?.remainingPercent
    }

    private static func groupKey(for title: String) -> String {
        if let range = title.range(of: " · ") {
            return String(title[..<range.lowerBound])
        }
        return ""
    }

    private static func periodRank(for title: String) -> PeriodRank {
        let lower = title.lowercased()
        if lower.contains("5시간") || lower.contains("세션") || lower.contains("session") ||
            lower.contains("five hour") || lower.range(of: #"\b5[\s-]*(h|hr|hour)s?\b"#, options: .regularExpression) != nil ||
            lower.contains("hourly") {
            return .fiveHour
        }
        if lower.contains("일간") || lower.contains("daily") || lower.contains("24h") || lower.contains("today") {
            return .daily
        }
        if lower.contains("주간") || lower.contains("weekly") || lower.contains("week") || lower.contains("7d") {
            return .weekly
        }
        if lower.contains("월간") || lower.contains("monthly") || lower.contains("month") || lower.contains("30d") {
            return .monthly
        }
        return .other
    }

    private static func subRank(for title: String) -> Int {
        let lower = title.lowercased()
        if lower.contains("전체 모델") || lower.contains("all models") {
            return 0
        }
        return 1
    }

    private static func extractPercent(from text: String) -> Int? {
        let digits = text.prefix(while: { $0.isNumber })
        return Int(digits)
    }

    private static func normalizeShortPeriod(_ raw: String) -> String {
        switch periodRank(for: raw) {
        case .fiveHour: return "5시간"
        case .daily: return "일간"
        case .weekly: return "주간"
        case .monthly: return "월간"
        case .other: return raw
        }
    }

    private static func normalizePeriodTitle(_ rawTitle: String, fallback: String) -> String {
        let rank = periodRank(for: rawTitle)
        switch rank {
        case .fiveHour:
            return "현재 세션 (5시간)"
        case .daily:
            return "일간"
        case .weekly:
            if rawTitle.localizedCaseInsensitiveContains("all models") || rawTitle.contains("전체 모델") {
                return "주간 (전체 모델)"
            }
            if let openParen = rawTitle.firstIndex(of: "("),
               let closeParen = rawTitle.firstIndex(of: ")"),
               openParen < closeParen {
                let inner = String(rawTitle[rawTitle.index(after: openParen)..<closeParen]).trimmingCharacters(in: .whitespaces)
                if !inner.isEmpty {
                    return "주간 (\(inner))"
                }
            }
            return "주간"
        case .monthly:
            return "월간"
        case .other:
            let cleaned = rawTitle.trimmingCharacters(in: .whitespaces)
            return cleaned.isEmpty ? fallback : cleaned
        }
    }

    private static func extractGenericTitle(from line: String, percentRange: Range<String.Index>, fallback: String) -> String {
        let prefixBeforeColon: String?
        if let colonIndex = line.firstIndex(of: ":"), colonIndex < percentRange.lowerBound {
            prefixBeforeColon = String(line[..<colonIndex]).trimmingCharacters(in: .whitespaces)
        } else {
            let prefix = String(line[..<percentRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            prefixBeforeColon = prefix.isEmpty ? nil : prefix
        }

        guard let label = prefixBeforeColon, !label.isEmpty else {
            return normalizePeriodTitle(line, fallback: fallback)
        }

        if let sepRange = label.range(of: " · ") {
            let group = String(label[..<sepRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            let period = String(label[sepRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !group.isEmpty {
                return "\(group) · \(normalizeShortPeriod(period))"
            }
        }

        return normalizePeriodTitle(label, fallback: label)
    }

    private static func extractResetFromLine(_ line: String) -> String {
        guard let resetRange = line.range(of: #"resets?\s*:?\s*"#, options: [.regularExpression, .caseInsensitive]) else {
            return ""
        }
        var raw = String(line[resetRange.upperBound...]).trimmingCharacters(in: .whitespaces)
        if let dotIdx = raw.range(of: " · ") {
            raw = String(raw[..<dotIdx.lowerBound])
        }
        raw = raw.trimmingCharacters(in: .whitespaces)
        while raw.hasSuffix(")") && raw.filter({ $0 == ")" }).count > raw.filter({ $0 == "(" }).count {
            raw.removeLast()
        }
        return formatResetText(raw.trimmingCharacters(in: .whitespaces))
    }

    private static func formatResetText(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        let outFormatter = DateFormatter()
        outFormatter.locale = Locale(identifier: "ko_KR")
        outFormatter.timeZone = TimeZone.current
        outFormatter.dateFormat = "M/d HH:mm"

        let isoWithFrac = ISO8601DateFormatter()
        isoWithFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = isoWithFrac.date(from: trimmed) {
            return outFormatter.string(from: date)
        }

        let isoBasic = ISO8601DateFormatter()
        if let date = isoBasic.date(from: trimmed) {
            return outFormatter.string(from: date)
        }

        var candidate = trimmed
        var sourceTimeZone = TimeZone.current

        if let tzRange = candidate.range(of: #"\(([^)]+)\)\s*$"#, options: .regularExpression) {
            let tzToken = String(candidate[tzRange])
                .trimmingCharacters(in: CharacterSet(charactersIn: "() \t"))
            if let tz = TimeZone(identifier: tzToken) ?? TimeZone(abbreviation: tzToken) {
                sourceTimeZone = tz
            }
            candidate = String(candidate[..<tzRange.lowerBound]).trimmingCharacters(in: .whitespaces)
        }

        candidate = candidate.replacingOccurrences(of: " at ", with: " ", options: .caseInsensitive)

        let formats = [
            "MMM d, yyyy h:mma",
            "MMM d, yyyy ha",
            "MMM d yyyy h:mma",
            "MMM d yyyy ha",
            "MMM d h:mma",
            "MMM d ha",
            "MMM d HH:mm",
            "yyyy-MM-dd HH:mm"
        ]

        let currentYear = Calendar.current.component(.year, from: Date())
        var defaultComps = DateComponents()
        defaultComps.year = currentYear
        defaultComps.month = 1
        defaultComps.day = 1
        defaultComps.hour = 0
        defaultComps.minute = 0
        defaultComps.second = 0

        let inFormatter = DateFormatter()
        inFormatter.locale = Locale(identifier: "en_US_POSIX")
        inFormatter.timeZone = sourceTimeZone
        inFormatter.defaultDate = Calendar(identifier: .gregorian).date(from: defaultComps)

        for format in formats {
            inFormatter.dateFormat = format
            if let date = inFormatter.date(from: candidate) {
                return outFormatter.string(from: date)
            }
        }

        return trimmed
    }
}
