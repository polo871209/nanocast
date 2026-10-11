import Foundation

@MainActor
final class SettingsCoordinator {
    private enum Surface {
        case window(SettingsWindowController)
        case process(SettingsProcessController)
    }

    private let surface: Surface

    init(core: AppCore) {
        switch ProcessRole.current {
        case .settings:
            surface = .window(
                SettingsWindowController(
                    core: core,
                    onClose: { [unowned core] in
                        core.mainApp?.beginClosing()
                        core.terminate()
                    }))
        case .main:
            surface = .process(SettingsProcessController(core: core))
        }
    }

    func showSettings(
        tab: SettingsTab? = nil, revealing target: SettingsTarget? = nil, handoff: SettingsHandoff? = nil
    ) {
        show(SettingsRequest(tab: tab, target: target, handoff: handoff))
    }

    func show(_ request: SettingsRequest) {
        switch surface {
        case .window(let window): window.show(request)
        case .process(let process): process.show(request)
        }
    }

    func showAbout() {
        showSettings(tab: .about)
    }

    func showBackupSettings() {
        showSettings(tab: .backup)
    }

    func focusExisting() -> Bool {
        switch surface {
        case .window(let window): window.focus()
        case .process(let process): process.focus()
        }
    }

    func closeSettings() {
        guard case .window(let window) = surface else { return }
        window.close()
    }
}
