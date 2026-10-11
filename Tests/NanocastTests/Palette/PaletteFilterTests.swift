import Testing

@testable import Nanocast

extension PaletteSuite {
    @Suite("Filter")
    struct PaletteFilterTests {
        struct Press: CustomTestStringConvertible, Sendable {
            let testDescription: String
            let mode: PaletteMode
            let expected: PaletteFilterAction

            var action: PaletteFilterAction {
                PaletteFilterAction.resolve(collapsed: false, mode: mode)
            }
        }

        @Test(arguments: [
            Press(
                testDescription: "the clipboard's type filter is what ⌘P has always opened",
                mode: .clipboard, expected: .clipboardFilter),
            Press(
                testDescription: "file search has a header filter of its own",
                mode: .fileSearch, expected: .fileSearchFilter),
            Press(
                testDescription: "the emoji picker exposes its category selector",
                mode: .emoji, expected: .emojiCategory),
            Press(
                testDescription: "the dictionary switches between dictionary and thesaurus",
                mode: .dictionary, expected: .dictionaryScope)
        ])
        func aScreenWithAHeaderMenuOpensIt(_ press: Press) {
            #expect(press.action == press.expected)
        }

        @Test(arguments: [PaletteMode.launcher, .calculatorHistory, .customCommands, .uninstall])
        func aScreenWithoutAHeaderFilterLeavesCommandPWithTheField(_ mode: PaletteMode) {
            #expect(PaletteFilterAction.resolve(collapsed: false, mode: mode) == .ignored)
        }

        @Test(arguments: [PaletteMode.clipboard, .fileSearch, .emoji, .launcher])
        func theCompactBarOpensNoFilter(_ mode: PaletteMode) {
            #expect(PaletteFilterAction.resolve(collapsed: true, mode: mode) == .ignored)
        }
    }
}
