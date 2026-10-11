import Testing

@testable import Nanocast

extension PaletteSuite {
    @Suite("Tabs")
    struct PaletteTabTests {
        @Test(arguments: [
            (PaletteMode.launcher, true, PaletteMode.clipboard),
            (.clipboard, true, .launcher),
            (.launcher, false, .launcher)
        ])
        func theRingStepsBetweenTheLauncherAndTheClipboard(
            _ mode: PaletteMode, _ clipboardEnabled: Bool, _ expected: PaletteMode
        ) {
            #expect(PaletteTabAction.destination(from: mode, clipboardEnabled: clipboardEnabled) == expected)
        }

        @Test(arguments: [PaletteMode.emoji, .fileSearch, .calculatorHistory, .customCommands])
        func aSubScreenExitsToTheLauncher(_ mode: PaletteMode) {
            #expect(PaletteTabAction.destination(from: mode, clipboardEnabled: true) == .launcher)
        }

        @Test func twoPressesRingBackToTheLauncher() {
            var mode = PaletteMode.launcher
            var visited: [PaletteMode] = []
            for _ in 0..<2 {
                mode = PaletteTabAction.destination(from: mode, clipboardEnabled: true)
                visited.append(mode)
            }
            #expect(visited == [.clipboard, .launcher])
        }
    }
}
