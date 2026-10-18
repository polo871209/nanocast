import AppKit

@MainActor
final class ClipboardCoordinator {
    private let clipboardStore: ClipboardStore
    private let clipboardManager: ClipboardManager
    private let settings: AppSettings
    private let appIndex: AppIndex
    private let palette: PaletteState
    private let windowController: PaletteWindowController
    private let paletteCoordinator: PaletteCoordinator
    private unowned let core: AppCore
    private var textTask: Task<Void, Never>?
    private var pasteSequence: PasteSequence?
    private let editRunner: ClipboardEditRunner
    private let sharer = ClipboardSharer()

    init(
        clipboardStore: ClipboardStore,
        clipboardManager: ClipboardManager,
        settings: AppSettings,
        appIndex: AppIndex,
        palette: PaletteState,
        windowController: PaletteWindowController,
        paletteCoordinator: PaletteCoordinator,
        core: AppCore
    ) {
        self.clipboardStore = clipboardStore
        self.clipboardManager = clipboardManager
        self.settings = settings
        self.appIndex = appIndex
        self.palette = palette
        self.windowController = windowController
        self.paletteCoordinator = paletteCoordinator
        self.core = core
        editRunner = ClipboardEditRunner(
            store: clipboardStore, palette: palette,
            editText: { [unowned core] in await core.editClipboardText($0) },
            showMessage: { [unowned core] in core.showMessage($0, tone: $1) })
    }

    func applyEnabled() {
        appIndex.setCommandsVisible([.clipboardHistory, .pasteSequentially], settings.clipboardEnabled)
        guard settings.clipboardEnabled else {
            core.applyClipboardTextSearch()
            clipboardManager.stop()
            if palette.mode == .clipboard { palette.prepare(mode: .launcher) }
            clipboardStore.close()
            return
        }
        clipboardStore.open()
        clipboardStore.maxAge = settings.clipboardRetention.maxAge
        clipboardManager.start()
        core.applyClipboardTextSearch()
        Task { clipboardStore.load() }
    }

    func followSearchResults(query: String, previous: [ClipboardItem], current: [ClipboardItem]) {
        guard palette.isVisible, palette.mode == .clipboard,
            palette.query.trimmingCharacters(in: .whitespaces) == query,
            previous.indices.contains(palette.selection)
        else { return }
        let selectedID = previous[palette.selection].id
        if let index = current.firstIndex(where: { $0.id == selectedID }) {
            palette.selection = index
        }
    }

    func applyRetention(_ retention: ClipboardRetention) {
        clipboardStore.maxAge = retention.maxAge
        clipboardStore.enforceLimits()
    }

    @discardableResult
    func activate(_ item: ClipboardItem, chord: ClipboardChord = .return) -> Bool {
        guard let action = settings.clipboardDefaultAction.action(for: chord, on: item) else {
            return false
        }
        perform(action, on: item)
        return true
    }

    func perform(_ action: ClipboardDefaultAction, on item: ClipboardItem) {
        switch action {
        case .paste: paste(item)
        case .copy: copyToClipboard(item)
        case .pastePlainText: pasteAsPlainText(item)
        }
    }

    func paste(_ item: ClipboardItem) {
        let target = paletteCoordinator.dismissForPaste()
        if Paster.paste(item, store: clipboardStore, into: target) {
            palette.selectClip(item, in: clipboardStore)
        } else {
            reportUnavailable(item)
        }
    }

    func pasteAsPlainText(_ item: ClipboardItem) {
        let target = paletteCoordinator.dismissForPaste()
        if Paster.pastePlainText(item, store: clipboardStore, into: target) {
            palette.selectClip(item, in: clipboardStore)
        }
    }

    func pasteKeepingWindowOpen(_ item: ClipboardItem) {
        guard Paster.write(item, store: clipboardStore) else { return reportUnavailable(item) }
        Paster.pasteContents(into: paletteCoordinator.pasteTarget, delivery: .inPlace)
    }

    func pasteNextInSequence() {
        let now = Date()
        if let pasteSequence, pasteSequence.isSettling(at: now) { return }
        guard let target = paletteCoordinator.pasteTarget else { return }
        clipboardManager.prepareForNanocastPasteboardMutation()
        var sequence = continuingPasteSequence(at: now)
        while let item = sequence.next(in: clipboardStore.items) {
            if paletteCoordinator.isVisible { paletteCoordinator.hidePalette() }
            guard Paster.write(item, store: clipboardStore) else { continue }
            sequence.recordPaste(changeCount: NSPasteboard.general.changeCount, at: now)
            pasteSequence = sequence
            Paster.pasteContents(
                into: target, delivery: .inPlace,
                completion: { [weak self] delivered, count in
                    guard let self, !delivered, NSPasteboard.general.changeCount == count else { return }
                    pasteSequence?.retryLastPaste(changeCount: count)
                    core.showMessage(
                        "Couldn’t paste. The item is on the clipboard.", tone: .danger)
                })
            return
        }
        core.showMessage("Nothing left to paste", tone: .neutral)
    }

    private func continuingPasteSequence(at now: Date) -> PasteSequence {
        let changeCount = NSPasteboard.general.changeCount
        if let pasteSequence, pasteSequence.continues(changeCount: changeCount, at: now) {
            return pasteSequence
        }
        return PasteSequence(history: clipboardStore.items, changeCount: changeCount, now: now)
    }

    private func reportUnavailable(_ item: ClipboardItem) {
        switch item.kind {
        case .text: return
        case .image:
            core.showMessage("That image is no longer available.", tone: .danger)
        case .file:
            core.showMessage("That file has moved or been deleted.", tone: .danger)
        }
    }

    func delete(_ item: ClipboardItem) {
        clipboardStore.remove(item)
        windowController.quickLook.close()
    }

    func deleteAllClips() async {
        guard
            await core.confirm(
                title: "Delete All Entries",
                message: "Are you sure you want to delete all clipboard history entries? Pinned entries are kept.",
                symbol: PaletteMode.clipboard.systemImage, confirmTitle: "Delete All")
        else { return }
        clearHistory()
        windowController.quickLook.close()
    }

    func clearHistory() {
        clipboardStore.open()
        clipboardStore.clearAll()
        if !settings.clipboardEnabled { clipboardStore.close() }
    }

    func copyToClipboard(_ item: ClipboardItem) {
        paletteCoordinator.hidePalette(restoreFocus: false)
        if Paster.copy(item, store: clipboardStore) {
            palette.selectClip(item, in: clipboardStore)
        } else {
            reportUnavailable(item)
        }
    }

    func copyColor(_ color: ColorValue, as format: ColorFormat) {
        paletteCoordinator.hidePalette(restoreFocus: false)
        Paster.copyPlainText(format.string(for: color))
    }

    func revealClip(_ item: ClipboardItem) {
        guard let url = clipURL(for: item) else { return }
        paletteCoordinator.hidePalette(restoreFocus: false)
        AppLauncher.showInFinder(url)
    }

    func toggleQuickLook(_ item: ClipboardItem) {
        guard let url = clipURL(for: item) else { return }
        // A captured image's file is named by UUID.
        let title = item.kind == .image ? "Image" : nil
        windowController.quickLook.toggle(url, title: title)
    }

    func share(_ item: ClipboardItem) {
        guard let anchor = paletteCoordinator.anchorView else { return }
        guard item.kind == .text else {
            if let url = clipURL(for: item) { sharer.share(file: url, from: anchor) }
            return
        }
        do {
            try sharer.share(text: item.text ?? "", from: anchor)
        } catch {
            core.showMessage("Couldn’t prepare the text to share", tone: .danger)
        }
    }

    func dragPayload(for item: ClipboardItem) -> ClipDragPayload? {
        let payload = item.dragPayload
        guard case .file = payload else { return payload }
        return clipURL(for: item).map(ClipDragPayload.file)
    }

    func openClip(_ item: ClipboardItem) {
        guard let url = clipURL(for: item) else { return }
        paletteCoordinator.hidePalette(restoreFocus: false)
        AppLauncher.open(url)
    }

    func copyClipPath(_ item: ClipboardItem) {
        guard let path = item.filePath else { return }
        paletteCoordinator.hidePalette(restoreFocus: false)
        Paster.copyPlainText(path)
        core.showMessage("Copied path")
    }

    func copyImageText(_ item: ClipboardItem) {
        guard let path = item.imagePath ?? item.filePath else { return }
        paletteCoordinator.hidePalette(restoreFocus: false)
        core.showProgress("Reading text…")
        let changeCount = NSPasteboard.general.changeCount
        textTask?.cancel()
        textTask = Task {
            do {
                let exists = await Task.detached { FileManager.default.fileExists(atPath: path) }.value
                try Task.checkCancellation()
                guard exists else { return reportUnavailable(item) }
                let text = try await ClipboardTextWorker.extract(item)
                guard !text.isEmpty else {
                    return core.showMessage("No text found", tone: .neutral)
                }
                guard NSPasteboard.general.changeCount == changeCount else {
                    return core.showMessage(
                        "Clipboard changed, text not copied", tone: .neutral)
                }
                Paster.copyPlainText(text)
                core.showMessage("Copied text")
            } catch is CancellationError {
            } catch {
                core.showMessage("Couldn’t read the text", tone: .danger)
            }
        }
    }

    private func clipURL(for item: ClipboardItem) -> URL? {
        let url = clipboardStore.imageURL(for: item) ?? clipboardStore.fileURL(for: item)
        guard let url, FileManager.default.fileExists(atPath: url.path) else {
            reportUnavailable(item)
            return nil
        }
        return url
    }

    func editClip(_ item: ClipboardItem) async {
        await editRunner.edit(item)
    }

    func togglePinnedClip(_ item: ClipboardItem) {
        clipboardStore.togglePinned(item)
        palette.selectClip(item, in: clipboardStore)
        palette.followToken = UUID()
    }
}

extension PaletteState {
    func selectClip(_ item: ClipboardItem, in store: ClipboardStore) {
        selection = store.rowIndex(of: item, in: query, filter: clipboardFilter) ?? 0
    }
}
