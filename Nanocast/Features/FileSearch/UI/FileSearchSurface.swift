import SwiftUI

struct FileSearchSurface: View {
    let url: URL
    @State private var sniffed: Sniffed?

    private struct Sniffed: Sendable {
        let url: URL
        let kind: FileSearchPreviewKind
        let text: String?
    }

    private nonisolated static let headLimit = 256 * 1024
    private nonisolated static let pdfKitByteLimit = 32 * 1_048_576

    private nonisolated static func inspect(_ url: URL) -> Sniffed {
        let sniffed =
            FileSearchPreviewKind(pathExtension: url.pathExtension) == .pdf
            ? Sniffed(url: url, kind: .pdf, text: nil) : readHead(of: url)
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard sniffed.kind == .pdf, size > pdfKitByteLimit else { return sniffed }
        return Sniffed(url: url, kind: .quickLook, text: nil)
    }

    var body: some View {
        surface.task(id: url) { await sniff() }
    }

    @ViewBuilder private var surface: some View {
        let sniffed = self.sniffed?.url == url ? self.sniffed : nil
        let declared = FileSearchPreviewKind(pathExtension: url.pathExtension)
        switch declared == .pdf ? sniffed?.kind : declared ?? sniffed?.kind {
        case .quickLook: QuickLookSurface(url: url)
        case .pdf: PDFSurface(url: url)
        case .media: FileSearchMediaPlayer(url: url)
        case .text: PlainTextSurface(text: sniffed?.text ?? "")
        case nil: Color.clear
        }
    }

    private func sniff() async {
        let declared = FileSearchPreviewKind(pathExtension: url.pathExtension)
        guard declared == nil || declared == .pdf else { return }
        let url = url
        let read = await Task.detached(priority: .userInitiated) { Self.inspect(url) }.value
        guard !Task.isCancelled else { return }
        sniffed = read
    }

    private nonisolated static func readHead(of url: URL) -> Sniffed {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return Sniffed(url: url, kind: .quickLook, text: nil)
        }
        defer { try? handle.close() }
        let head = (try? handle.read(upToCount: headLimit)) ?? Data()
        let kind = FileSearchPreviewKind(
            pathExtension: url.pathExtension, head: head, isWholeFile: head.count < headLimit)
        let text = kind == .text ? String(decoding: head, as: UTF8.self) : nil
        return Sniffed(url: url, kind: kind, text: text)
    }
}
