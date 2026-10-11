import AppKit
import SwiftUI

@MainActor
final class MessageHUDController {
    private let presenter: HUDPresenter
    private let settings: AppSettings

    init(settings: AppSettings, presenter: HUDPresenter) {
        self.settings = settings
        self.presenter = presenter
    }

    func show(message: String, tone: DialogTone = .success) {
        presenter.show(
            MessageHUDView(message: message, accessory: .tone(tone)).environment(\.metrics, metrics))
    }

    func showProgress(message: String) {
        presenter.show(
            MessageHUDView(message: message, accessory: .progress).environment(\.metrics, metrics),
            dwells: false)
    }

    func dismiss() {
        presenter.dismiss()
    }

    private var metrics: InterfaceMetrics { settings.interfaceSize.metrics }
}
