import Foundation

@main
struct ParserTests {
    static func main() {
        testClaudeParser()
        testAgyParser()
        testGenericParser()
        print("All ParserTests passed.")
    }

    static func testClaudeParser() {
        let sample = """
        You are currently using your subscription to power your Claude Code usage

        Current week (Fable): 0% used · resets Dec 23 at 12am (Asia/Seoul)
        Current week (all models): 34% used · day 6 of 7 · resets Dec 23 at 12am (Asia/Seoul)
        Current session: 11% used · 1h 18m of 5h · resets Dec 21 at 9pm (Asia/Seoul)
        """
        let parsed = UsageParser.parseClaude(sample)
        assert(parsed.items.count == 3, "Expected 3 Claude items, got \(parsed.items.count)")
        assert(parsed.primaryRemainingPercent == 89, "Expected 89%, got \(String(describing: parsed.primaryRemainingPercent))")
        assert(parsed.items[0].title == "현재 세션 (5시간)", "Expected session first, got \(parsed.items[0].title)")
        assert(parsed.items[0].resetText == "12/21 21:00", "Expected formatted resetText, got \(parsed.items[0].resetText)")
        assert(parsed.items[1].title == "주간 (전체 모델)", "Expected all models second, got \(parsed.items[1].title)")
        assert(parsed.items[1].remainingPercent == 66, "Expected 66%, got \(String(describing: parsed.items[1].remainingPercent))")
        assert(parsed.items[2].title == "주간 (Fable)", "Expected Fable third, got \(parsed.items[2].title)")
        assert(parsed.items[2].remainingPercent == 100, "Expected 100%, got \(String(describing: parsed.items[2].remainingPercent))")
    }

    static func testAgyParser() {
        let sample = "Gemini Models\tWeekly Limit Remaining\t74%\t2026-12-21T10:17:57Z\n"
            + "Gemini Models\tFive Hour Limit Remaining\t98%\t2026-12-21T09:48:03Z\n"
            + "Claude and GPT models\tWeekly Limit Remaining\t0%\t2026-12-21T12:58:29Z\n"
            + "Claude and GPT models\tFive Hour Limit Remaining\tdisabled\t\n"

        let parsed = UsageParser.parseAgy(sample)
        assert(parsed.items.count == 4, "Expected 4 AGY items, got \(parsed.items.count)")
        assert(parsed.primaryRemainingPercent == 98, "Expected 98%, got \(String(describing: parsed.primaryRemainingPercent))")
        assert(parsed.items[0].title == "Gemini Models · 5시간", "Expected Gemini 5h first, got \(parsed.items[0].title)")
        assert(parsed.items[1].title == "Gemini Models · 주간", "Expected Gemini weekly second, got \(parsed.items[1].title)")
        assert(parsed.items[2].title == "Claude and GPT models · 5시간", "Expected Claude/GPT 5h third, got \(parsed.items[2].title)")
        assert(parsed.items[2].isDisabled == true, "Expected disabled item at index 2")
        assert(parsed.items[2].remainingPercent == nil, "Expected nil remainingPercent for disabled")
        assert(parsed.items[3].title == "Claude and GPT models · 주간", "Expected Claude/GPT weekly fourth, got \(parsed.items[3].title)")
    }

    static func testGenericParser() {
        let sample = """
        Monthly limit: 25% used · resets Jan 1 at 9am (Asia/Seoul)
        Weekly limit (all models): 40% used · resets Dec 28 at 9am (Asia/Seoul)
        5h limit: 85% left (resets Dec 23 at 3:30pm (Asia/Seoul))
        """
        let parsed = UsageParser.parse(provider: .codex, output: sample)
        assert(parsed.items.count == 3, "Expected 3 generic items, got \(parsed.items.count)")
        assert(parsed.primaryRemainingPercent == 85, "Expected 85%, got \(String(describing: parsed.primaryRemainingPercent))")
        assert(parsed.items[0].title == "현재 세션 (5시간)", "Expected 5h first, got \(parsed.items[0].title)")
        assert(parsed.items[0].remainingPercent == 85, "Expected 85%, got \(String(describing: parsed.items[0].remainingPercent))")
        assert(parsed.items[0].resetText == "12/23 15:30", "Expected 12/23 15:30, got \(parsed.items[0].resetText)")
        assert(parsed.items[1].title == "주간 (전체 모델)", "Expected weekly second, got \(parsed.items[1].title)")
        assert(parsed.items[1].remainingPercent == 60, "Expected 60%, got \(String(describing: parsed.items[1].remainingPercent))")
        assert(parsed.items[2].title == "월간", "Expected monthly third, got \(parsed.items[2].title)")
        assert(parsed.items[2].remainingPercent == 75, "Expected 75%, got \(String(describing: parsed.items[2].remainingPercent))")

        let tabSample = "Model X\tWeekly Limit\t70%\t2026-12-28T10:00:00Z\nModel X\t5h Limit\t90%\t2026-12-23T05:00:00Z\n"
        let tabParsed = UsageParser.parse(provider: .gemini, output: tabSample)
        assert(tabParsed.items.count == 2, "Expected 2 tab items, got \(tabParsed.items.count)")
        assert(tabParsed.items[0].title == "Model X · 5시간", "Expected Model X 5h first, got \(tabParsed.items[0].title)")
        assert(tabParsed.items[1].title == "Model X · 주간", "Expected Model X weekly second, got \(tabParsed.items[1].title)")
        assert(tabParsed.primaryRemainingPercent == 90, "Expected 90%, got \(String(describing: tabParsed.primaryRemainingPercent))")
    }
}
