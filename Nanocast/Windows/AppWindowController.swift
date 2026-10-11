import AppKit
import SwiftUI

private final class AppWindow: NSWindow {
    var closesOnEscape = false

    override func cancelOperation(_ sender: Any?) {
        if closesOnEscape { close() } else { super.cancelOperation(sender) }
    }
}

@MainActor
final class AppWindowController: NSObject, NSWindowDelegate {
    private let title: String
    private let contentSize: CGSize
    private let minimumSize: CGSize
    private let isResizable: Bool
    private let autosaveName: String?
    private let activation: ActivationPolicy?
    private let closesOnEscape: Bool
    private let onClose: (() -> Void)?
    private var window: NSWindow?
    private var chrome: WindowChrome?

    init(
        title: String, contentSize: CGSize, minimumSize: CGSize? = nil, resizable: Bool = false,
        autosaveName: String? = nil, activation: ActivationPolicy?, closesOnEscape: Bool = false,
        onClose: (() -> Void)? = nil
    ) {
        self.title = title
        self.contentSize = contentSize
        self.minimumSize = minimumSize ?? contentSize
        self.isResizable = resizable
        self.autosaveName = autosaveName
        self.activation = activation
        self.closesOnEscape = closesOnEscape
        self.onClose = onClose
    }

    @discardableResult
    func show<Content: View>(
        chrome: WindowChrome? = nil, orderFront: Bool = true, @ViewBuilder content: () -> Content
    ) -> Bool {
        let root = content()
        return show(chrome: chrome, orderFront: orderFront) {
            let hosting = NSHostingController(rootView: root.motionScope())
            hosting.sizingOptions = []
            return hosting
        }
    }

    @discardableResult
    func show(
        chrome: WindowChrome? = nil, orderFront: Bool = true, contentViewController: () -> NSViewController
    ) -> Bool {
        if let window {
            if orderFront { raise(window) }
            return false
        }
        activation?.windowWillOpen()
        let window = makeWindow(content: contentViewController(), chrome: chrome)
        self.chrome = chrome
        self.window = window
        activation?.windowDidOpen(window)
        if orderFront { raise(window) }
        return true
    }

    @discardableResult
    func focus() -> Bool {
        guard let window else { return false }
        raise(window)
        return true
    }

    func close() {
        window?.close()
    }

    /// The title bar sits inside the frame but outside the layout area, so it is added back.
    func fitContent(width: CGFloat, height: CGFloat) {
        guard let window else { return }
        let titlebar = window.frame.height - window.contentLayoutRect.height
        let size = CGSize(width: width, height: height + titlebar)
        guard window.contentMinSize != size else { return }
        let top = window.frame.maxY
        window.contentMinSize = size
        window.setContentSize(size)
        var frame = window.frame
        frame.origin.y = top - frame.height
        window.setFrame(frame, display: true, animate: false)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window else { return }
        self.window = nil
        self.chrome = nil
        activation?.windowDidClose(window)
        onClose?()
    }

    private func makeWindow(content: NSViewController, chrome: WindowChrome?) -> NSWindow {
        var style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        if isResizable { style.insert(.resizable) }
        let window = AppWindow(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: style,
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.closesOnEscape = closesOnEscape
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        // AppKit would otherwise resurrect the window at launch, before anything is wired up.
        window.isRestorable = false
        window.contentMinSize = minimumSize
        window.delegate = self
        // Before the content: a bridged SwiftUI toolbar restores the title flags it mounted over.
        chrome?.install(in: window)

        window.contentViewController = content
        // `contentViewController` resets the frame to the controller's fitting size.
        window.setContentSize(contentSize)

        if let autosaveName {
            window.setFrameAutosaveName(autosaveName)
            if !window.setFrameUsingName(autosaveName) { window.center() }
        } else {
            window.center()
        }
        return window
    }

    private func raise(_ window: NSWindow) {
        if window.isMiniaturized { window.deminiaturize(nil) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // `NSApp.activate` is async, so re-assert next turn — never onto a window closed since.
        DispatchQueue.main.async { [weak self, weak window] in
            guard let window, self?.window === window else { return }
            window.makeKeyAndOrderFront(nil)
        }
    }
}
