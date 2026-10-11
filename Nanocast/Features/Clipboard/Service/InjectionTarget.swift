import AppKit

protocol InjectableTextView where Self: NSTextView {}

extension NoteTextView: InjectableTextView {}

enum InjectionTarget {
    case external(NSRunningApplication)
    case ownEditor(any InjectableTextView)

    @MainActor
    static func current() -> InjectionTarget? {
        guard let keyWindow = NSApp.keyWindow else {
            return NSWorkspace.shared.frontmostApplication.map(InjectionTarget.external)
        }
        return (keyWindow.firstResponder as? any InjectableTextView).map(InjectionTarget.ownEditor)
    }

    @MainActor
    static func behindPalette(ownWindow: NSWindow?, app: NSRunningApplication?) -> InjectionTarget? {
        if let editor = ownWindow?.firstResponder as? any InjectableTextView { return .ownEditor(editor) }
        return app.map(InjectionTarget.external)
    }

    var externalApp: NSRunningApplication? {
        guard case .external(let app) = self else { return nil }
        return app
    }

    var ownEditor: (any InjectableTextView)? {
        guard case .ownEditor(let editor) = self else { return nil }
        return editor
    }
}
