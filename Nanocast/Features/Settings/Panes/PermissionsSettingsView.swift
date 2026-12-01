import Combine
import SwiftUI

struct PermissionsSettingsView: View {
    @Environment(AppCore.self) private var core
    @Environment(MainAppLink.self) private var mainApp
    @State private var appControl = Permissions.appControlAccess()
    @State private var fullDiskAccess = Permissions.hasFullDiskAccess()
    @State private var screenRecordingGranted = Permissions.isScreenRecordingGranted()
    private let refreshTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    HStack(spacing: Theme.Spacing.lg) {
                        HStack(spacing: Theme.Spacing.xs) {
                            Image(
                                systemName: appControl == .granted
                                    ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                            )
                            .accessibilityHidden(true)
                            Text(appControl.title)
                        }
                        .foregroundStyle(appControl == .granted ? Color.green : .orange)
                        Button(appControl == .notGranted ? "Grant Access…" : "Open…") {
                            Permissions.openAccessibilitySettings()
                        }
                        .help("Opens Privacy & Security › \(Permissions.appControlName).")
                    }
                } label: {
                    HStack(spacing: Theme.Spacing.lg) {
                        SettingsSymbolTile(
                            symbol: "accessibility.fill", tint: SettingsTab.permissions.tint, scale: .feature)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            SettingsRowTitle(.permissionsAccessibility, PrivacySettings.current.appControl)
                            Group {
                                if appControl == .limited {
                                    Text("Nanocast can control only the apps you choose.")
                                } else {
                                    Text("Allows pasting and window management.")
                                }
                            }
                            .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                SettingsSectionHeader(.permissionsAccessibility)
            }

            Section {
                LabeledContent {
                    HStack(spacing: Theme.Spacing.lg) {
                        HStack(spacing: Theme.Spacing.xs) {
                            Image(systemName: fullDiskAccessStatus.symbol)
                                .accessibilityHidden(true)
                            Text(fullDiskAccessStatus.title)
                        }
                        .foregroundStyle(fullDiskAccessStatus.tint)
                        Button(fullDiskAccess ? "Open…" : "Open Privacy Settings…") {
                            Permissions.openFullDiskAccessSettings()
                        }
                        .help("Open Privacy & Security and select Full Disk Access.")
                    }
                } label: {
                    HStack(spacing: Theme.Spacing.lg) {
                        SettingsSymbolTile(symbol: "internaldrive.fill", tint: .gray, scale: .feature)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            SettingsRowTitle(.permissionsFullDiskAccess, "Full Disk Access")
                            Text("Allows File Search and finding protected app leftovers.")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                SettingsSectionHeader(.permissionsFullDiskAccess)
            } footer: {
                Text("Open Privacy & Security and select Full Disk Access.")
            }

            Section {
                LabeledContent {
                    HStack(spacing: Theme.Spacing.lg) {
                        HStack(spacing: Theme.Spacing.xs) {
                            Image(systemName: screenRecordingStatus.symbol)
                                .accessibilityHidden(true)
                            Text(screenRecordingStatus.title)
                        }
                        .foregroundStyle(screenRecordingStatus.tint)
                        Button(screenRecordingGranted ? "Open…" : "Grant Access…") {
                            Permissions.requestScreenRecording()
                            Permissions.openScreenRecordingSettings()
                        }
                        .help("Opens Privacy & Security › Screen & System Audio Recording.")
                    }
                } label: {
                    HStack(spacing: Theme.Spacing.lg) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: SettingsListMetrics.iconSize - Theme.Spacing.xs))
                            .frame(width: SettingsListMetrics.iconSize)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            SettingsRowTitle(.permissionsScreenRecording, "Screen Recording")
                            Text("Takes screenshots and shows window previews.")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                SettingsSectionHeader(.permissionsScreenRecording)
            }
        }
        .formStyle(.grouped)
        .settingsScrollTarget(.permissions)
        .onAppear(perform: refresh)
        .onReceive(refreshTimer) { _ in refresh() }
    }

    private var fullDiskAccessStatus: (title: String, symbol: String, tint: Color) {
        fullDiskAccess
            ? ("Granted", "checkmark.circle.fill", .green)
            : ("Not granted", "exclamationmark.triangle.fill", .orange)
    }

    private var screenRecordingStatus: (title: String, symbol: String, tint: Color) {
        screenRecordingGranted
            ? ("Granted", "checkmark.circle.fill", .green)
            : ("Not granted", "exclamationmark.triangle.fill", .orange)
    }

    private func refresh() {
        let access = Permissions.appControlAccess()
        if access != appControl { appControl = access }
        let diskAccess = Permissions.hasFullDiskAccess()
        if diskAccess != fullDiskAccess {
            fullDiskAccess = diskAccess
            mainApp.send(.refreshFileAccess)
        }
        let screenRecording = Permissions.isScreenRecordingGranted()
        if screenRecording != screenRecordingGranted { screenRecordingGranted = screenRecording }
    }
}
