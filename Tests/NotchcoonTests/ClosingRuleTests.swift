import Testing
@testable import Notchcoon

struct ClosingRuleTests {
    @Test(arguments: [
        // Closes the seventh time in a row outside, and coming back starts the count again.
        ("IOOOOOO", true, false), ("IOOOOOOO", true, true), ("OOOOOOO", true, true),
        ("IOOOOOOIOOOOOO", true, false), ("IOOOOOOIOOOOOOO", true, true),
        // Opened without the mouse, it waits for the pointer.
        ("OOOOOOOOOOOO", false, false), ("OOOOOOOOOOOOIOOOOOOO", false, true), ("PPPPPPPPPPPP", false, false),
        // Busy, or dragging the song bar past the edge.
        ("IBBBBBBBBBBBB", true, false), ("IBOOOOOOO", true, true), ("BOOOOOOO", false, true),
        ("IPPPPPPPPPPPP", true, false), ("IPOOOOOOO", true, true),
        // Pressing after leaving, in another app, does not hold it.
        ("IOOPPOOO", true, true), ("IOPPPPPP", true, true),
        // Files that leave again do not hold it.
        ("IFFFFFFF", true, true),
    ])
    /// Each step is where the pointer is. I: inside, O: outside, B: outside but busy, P: outside with the button pressed, F: the same with files.
    func closesOnlyAtTheEnd(steps: String, hovered: Bool, closes: Bool) {
        var rule = ClosingRule(hasEntered: hovered)
        let answers = steps.map {
            rule.shouldClose(isInside: $0 == "I", isBusy: $0 == "B", isPressed: $0 == "P" || $0 == "F", isWelcomingFiles: $0 == "F")
        }
        #expect(answers.last == closes)
        #expect(!answers.dropLast().contains(true))
    }

    @Test func staysClosedUntilThePointerLeaves() {
        var rule = OpeningRule()
        var answers = [rule.shouldOpen(isHovered: true)]
        rule.staysClosed = true
        // The window changes size under the pointer, for example when a song starts. Then it leaves, and comes back.
        for isHovered in [true, true, false, true] { answers.append(rule.shouldOpen(isHovered: isHovered)) }
        #expect(answers == [true, false, false, false, true])
    }
}
