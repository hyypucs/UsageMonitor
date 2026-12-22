import Foundation

@main
struct ParserTests {
    static func main() {
        testClaudeParser()
        testAgyParser()
        print("All ParserTests passed.")
    }

    static func testClaudeParser() {
        let sample = """
        You are currently using your subscription to power your Claude Code usage

        Current session: 11% used · 1h 18m of 5h · resets Dec 21 at 9pm (Asia/Seoul)
        Current week (all models): 34% used · day 6 of 7 · resets Dec 23 at 12am (Asia/Seoul)
        Current week (Fable): 0% used · resets Dec 23 at 12am (Asia/Seoul)
        """
        let parsed = UsageParser.parseClaude(sample)
        assert(parsed.items.count == 3, "Expected 3 Claude items, got \(parsed.items.count)")
        assert(parsed.primaryRemainingPercent == 89, "Expected 89%, got \(String(describing: parsed.primaryRemainingPercent))")
        assert(parsed.items[1].remainingPercent == 66, "Expected 66%, got \(String(describing: parsed.items[1].remainingPercent))")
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
        assert(parsed.items[3].isDisabled == true, "Expected disabled item")
        assert(parsed.items[3].remainingPercent == nil, "Expected nil remainingPercent for disabled")
    }
}
