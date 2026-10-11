import Foundation
import Testing
import XCUIAutomation

extension DesktopTests {
    @MainActor
    @Suite("Launcher")
    struct LauncherTests {
        private let favorites = [
            "customCommandsEnabled": "YES",
            "favoriteApps": #"("command:calculator-history","command:search-custom-commands")"#
        ]

        @Test(arguments: Launch.palettes)
        func rightClickTargetsTheClickedRowInsteadOfTheFirstFavorite(_ layout: Launch) async throws {
            try await EndToEnd.run(layout, preferences: favorites) { desktop in
                if layout == .compact { desktop.key(.downArrow) }
                let history = desktop.app.staticTexts["Calculator History"]
                let commands = desktop.app.staticTexts["Search Custom Commands"]
                try history.requireVisible()
                try commands.requireVisible()
                try #require(history.frame.midY < commands.frame.midY)
                commands.rightClick()
                try desktop.app.textFields["Search for actions…"].requireText("")
                try desktop.button(startingWith: "Hide from Search").clickWhenReady()
                try commands.requireGone()
                try history.clickWhenReady()
                try desktop.search("calculatorHistory").requireText("")
            }
        }

        @Test(arguments: Launch.palettes)
        func reorderingFavoritesPreservesSelectionAndNumberedShortcuts(_ layout: Launch) async throws {
            try await EndToEnd.run(layout, preferences: favorites) { desktop in
                if layout == .compact { desktop.key(.downArrow) }
                let history = desktop.app.staticTexts["Calculator History"]
                let commands = desktop.app.staticTexts["Search Custom Commands"]
                try history.requireVisible()
                try commands.requireVisible()
                try #require(history.frame.midY < commands.frame.midY)
                desktop.key(.downArrow, [.command, .option])
                try #require(commands.frame.midY < history.frame.midY)
                desktop.key(.return)
                try desktop.search("calculatorHistory").requireText("")
                desktop.key(.escape)
                try desktop.search().requireText("")
                desktop.command("1")
                try desktop.search("customCommands").requireText("")
                desktop.key(.escape)
                try desktop.search().requireText("")
                desktop.command("2")
                try desktop.search("calculatorHistory").requireText("")
            }
        }

        @Test(arguments: Launch.palettes)
        func favoritesAndHiddenCommandsSurviveRelaunch(_ layout: Launch) async throws {
            try await EndToEnd.run(layout) { desktop in
                let name = "Calculator History"
                try desktop.find(name)
                try desktop.action("Add to Favorites")
                try checkFavorite(desktop)
                try desktop.relaunch()
                try desktop.find(name)
                try checkFavorite(desktop)
                try desktop.action("Hide from Search")
                try desktop.app.staticTexts[name].requireGone()
                try desktop.relaunch()
                desktop.app.typeText(name)
                try desktop.search().requireText(name)
                try desktop.app.staticTexts[name].requireGone()
                desktop.key(.escape)
                try desktop.find("Define Word")
            }
        }

        private func checkFavorite(_ desktop: Desktop) throws {
            desktop.command("k")
            try desktop.button(startingWith: "Remove from Favorites").requireVisible()
            desktop.key(.escape)
            try desktop.app.textFields["Search for actions…"].requireGone()
        }
    }
}
