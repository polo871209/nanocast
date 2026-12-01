import Foundation
import Testing

@testable import Nanocast

extension BackupSuite {
    @Suite("Settings")
    struct SettingsBackupTests {
        @Test @MainActor func importReportCarriesOnlyAffectedFeaturesAcrossProcesses() throws {
            var summary = BackupApplier.Summary()
            let empty = BackupActions.report(summary)
            #expect(empty.setup.isEmpty && empty.skipped.isEmpty)
            summary.settings = SettingsBackup.ApplySummary(windowLayouts: 1, windowRooms: 2)
            summary.notes = 3
            summary.skippedShortcuts.unsupportedHyperKey = true
            summary.skippedShortcuts.unsupported = 2
            summary.skippedShortcuts.unsupportedWindows = 1
            let report = BackupActions.report(summary)
            #expect(report.setup == [.pane(.notes), .pane(.windowManagement), .hyperKey])
            #expect(report.skipped.count == 3)
            #expect(report.skipped.compactMap(\.destination) == [.hyperKey, .pane(.windowManagement)])
            let data = try JSONEncoder().encode(SettingsHandoff.backupReport(report))
            let decoded = try JSONDecoder().decode(SettingsHandoff.self, from: data)
            guard case .backupReport(let received) = decoded else {
                Issue.record("Expected an import report")
                return
            }
            #expect(received == report)
        }

        @Test @MainActor func reviewSeparatesConsentPermissionsAndOptionalResults() throws {
            let preferences = try ScratchDefaults("import-review")
            let settings = AppSettings(defaults: preferences.defaults)
            let visibility = VisibilityStore(defaults: preferences.defaults)
            func review(
                _ feature: SetupFeature, access: Bool = true,
                index: FileIndexer.Status = .building(items: 1), hyper: HyperKeyManager.Status = .active,
                modifierTapsNeedAccessibility: Bool = false
            ) -> Bool {
                feature.needsReview(
                    settings: settings, visibility: visibility, hasAppControl: access,
                    fileIndex: index, hyperKey: hyper,
                    modifierTapsNeedAccessibility: modifierTapsNeedAccessibility)
            }
            #expect(review(.pane(.windowManagement)))
            settings.windowManagementEnabled = true
            #expect(review(.pane(.windowManagement), access: false))
            #expect(!review(.pane(.windowManagement)))
            settings.fileSearchEnabled = true
            settings.fileSearchShowInLauncher = false
            #expect(review(.pane(.fileSearch)))
            settings.fileSearchShowInLauncher = true
            #expect(review(.pane(.fileSearch), index: .needsAccess))
            #expect(!review(.pane(.fileSearch)))
            settings.hyperKey = .capsLock
            #expect(review(.hyperKey, hyper: .needsAccessibility))
            #expect(!review(.hyperKey))
            #expect(review(.modifierShortcuts, modifierTapsNeedAccessibility: true))
            #expect(!review(.modifierShortcuts, access: false))
        }

        @Test func everyRawValueIsAPersistedSpellingSoACaseRenameCannotMoveOne() {
            let persistedKeys: Set<String> = [
                "clipboardEnabled", "clipboardTextSearchEnabled", "clipboardRetentionDays",
                "clipboardDefaultAction", "clipboardDisabledApps", "hyperKeyPhysicalKey",
                "hyperKeyIncludesShift", "hyperKeyQuickPress", "hyperKeySecureInputCompatibility", "emojiEnabled",
                "emojiSkinTone", "emojiGridColumns", "showInMenuBar", "automaticallyCheckForUpdates",
                "popToRootTimeout", "escapeKeyBehavior", "appearance", "calculatorNumberStyle",
                "interfaceSize", "compactMode", "compactBarCommands", "launcherSearchScopes",
                "launcherShowsSuggestions", "rootSearchSensitivity", "openOnCursorScreen",
                "autoSwitchInputSource", "paletteDraggable", "palettePosition", "animationsEnabled", "iconStyle",
                "paletteExpandedCenterDisplays", "fileSearchEnabled", "fileSearchScopes",
                "fileSearchIgnorePatterns", "fileSearchRemovedDefaultPatterns", "fileSearchShowInLauncher",
                "fileSearchIncludesHiddenFiles", "notesEnabled", "notesRendersMarkdown",
                "notesShowsFormattingBar", "notesShowsInMenuBar", "notesFolder", "customCommandsEnabled",
                "customCommandsShowInLauncher", "screenshotSaveFolder", "screenRecordingSaveFolder",
                "screenRecordingFormat", "screenRecordingQuality", "screenRecordingSystemAudio",
                "screenRecordingMicrophone", "screenRecordingMicrophoneID", "screenRecordingShowsClicks",
                "screenRecordingCamera", "screenRecordingCameraID", "screenRecordingCameraDiameter",
                "navigationEnabled", "menuSearchDisabledApps",
                "menuSearchShowsAppleMenu", "windowSwitcherExcludedApps", "windowManagementEnabled",
                "windowManagementShowInLauncher",
                "windowManagementGap", "windowManagementCycleMode", "windowManagementWrapDisplays",
                "windowManagementKeepProportions", "windowLayoutsShowInLauncher",
                "windowRoomsShowInLauncher", "settingsFileEnabled"
            ]
            #expect(Set(AppSettingsKey.allCases.map(\.rawValue)) == persistedKeys)
        }

        @Test func everyPreferenceIsClassifiedExactlyOnce() {
            let keys = Set(AppSettingsKey.allCases.map(\.rawValue))
            let mirrored = SettingsBackupCoverage.mirrored.values.map(\.rawValue)
            let excluded = Set(SettingsBackupCoverage.deliberatelyExcluded.keys)
            #expect(keys.subtracting(mirrored).subtracting(excluded).isEmpty)
            #expect(excluded.subtracting(keys).isEmpty)
            #expect(excluded.isDisjoint(with: mirrored))
            #expect(Dictionary(grouping: mirrored, by: { $0 }).filter { $0.value.count > 1 }.keys.isEmpty)
        }

        @Test(arguments: [
            ("fileSearchEnabled", AppSettingsKey.fileSearchEnabled),
            ("fileSearchScopes", .fileSearchScopes),
            ("fileSearchIgnorePatterns", .fileSearchIgnorePatterns),
            ("fileSearchRemovedDefaultPatterns", .fileSearchRemovedDefaultPatterns),
            ("notesEnabled", .notesEnabled),
            ("compactBarCommands", .compactBarCommands),
            ("notesRendersMarkdown", .notesRendersMarkdown),
            ("notesShowsFormattingBar", .notesShowsFormattingBar),
            ("notesShowsInMenuBar", .notesShowsInMenuBar),
            ("clipboardEnabled", .clipboardEnabled),
            ("screenRecordingFormat", .screenRecordingFormat),
            ("screenRecordingQuality", .screenRecordingQuality),
            ("emojiEnabled", .emojiEnabled),
            ("emojiGridColumns", .emojiGridColumns)
        ])
        func backedUpFieldsReadTheMatchingPreference(_ field: String, _ key: AppSettingsKey) {
            #expect(SettingsBackupCoverage.mirrored[field] == key)
        }

        @Test(arguments: [AppSettingsKey.clipboardTextSearchEnabled, .settingsFileEnabled])
        func capabilityGrantsStayOutOfBackups(_ key: AppSettingsKey) {
            #expect(SettingsBackupCoverage.deliberatelyExcluded[key.rawValue] != nil)
            #expect(!SettingsBackupCoverage.mirrored.values.contains(key))
        }

        @Test(arguments: SettingsBackupCoverage.deliberatelyExcluded.sorted { $0.key < $1.key })
        func eachExclusionExplainsItsReason(_ key: String, _ reason: String) {
            let trimmed = reason.trimmingCharacters(in: .whitespaces)
            #expect(trimmed.count > key.count)
            #expect(trimmed.contains(" "))
        }

        @Test func externalFieldsHaveNoPreferenceKeyOrMirror() {
            let external = Set(SettingsBackupCoverage.externallySourced.keys)
            #expect(external.isDisjoint(with: SettingsBackupCoverage.mirrored.keys))
            #expect(external.isDisjoint(with: AppSettingsKey.allCases.map(\.rawValue)))
        }
    }
}
