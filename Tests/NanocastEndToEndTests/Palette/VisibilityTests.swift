import Foundation
import Testing
import XCUIAutomation

extension DesktopTests {
    @MainActor
    @Suite("Search Visibility")
    struct VisibilityTests {
        @Test(arguments: Launch.palettes)
        func disabledCustomCommandsDisappearFromBothSearchSurfaces(_ layout: Launch) async throws {
            let commands = """
                [
                  {"id":"\(UUID())","name":"Cobalt One","command":"true","isEnabled":true},
                  {"id":"\(UUID())","name":"Cobalt Two","command":"true","isEnabled":false}
                ]
                """
            let data = commands.utf8.map { String(format: "%02x", $0) }.joined()
            let preferences = [
                "customCommandsEnabled": "YES", "customCommands": "<\(data)>"
            ]
            try await EndToEnd.run(layout, preferences: preferences) { desktop in
                let rows = desktop.app.staticTexts
                desktop.app.typeText("Cobalt")
                try desktop.search().requireText("Cobalt")
                try rows["Cobalt One"].requireVisible()
                try rows["Cobalt Two"].requireGone()

                desktop.key(.escape)
                try desktop.launch("Search Custom Commands")
                try desktop.search("customCommands").requireText("")
                try rows["Cobalt One"].requireVisible()
                try rows["Cobalt Two"].requireGone()
            }
        }

        @Test(arguments: Launch.palettes)
        func switchingOffFeaturesRemovesTheirCommandsFromSearch(_ layout: Launch) async throws {
            let disabled = ["notesEnabled": "NO", "emojiEnabled": "NO"]
            try await EndToEnd.run(layout, preferences: disabled) { desktop in
                let commands = ["Show Notes", "Search Notes", "Create Note", "Search Emoji & Symbols"]
                for name in commands {
                    desktop.app.typeText(name)
                    try desktop.search().requireText(name)
                    try desktop.app.staticTexts[name].requireGone()
                    desktop.key(.escape)
                    try desktop.search().requireText("")
                }
                try desktop.find("Calculator History")
            }
        }
    }
}
