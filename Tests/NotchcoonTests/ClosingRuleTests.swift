import Testing
@testable import Notchcoon

struct ClosingRuleTests {
    @Test(arguments: [
        // Closes the second time in a row outside.
        ("IOO", true, true), ("IOIO", true, false), ("OO", true, true),
        // Opened without the mouse, it waits for the pointer.
        ("OOOO", false, false), ("OOIOO", false, true), ("PPPP", false, false),
        // Busy, or dragging the song bar past the edge.
        ("IBBBB", true, false), ("IBOO", true, true), ("BOO", false, true), ("IPPPP", true, false), ("IPOO", true, true),
        // Files that leave again do not hold it.
        ("IFF", true, true),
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
}
