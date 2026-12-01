import CoreGraphics

enum ScreenRecordingQuality: String, CaseIterable, Identifiable, Sendable {
    case original
    case fullHD = "1080p"
    case hd = "720p"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .original: "Original"
        case .fullHD: "1080p (Full HD)"
        case .hd: "720p (HD)"
        }
    }

    /// The even pixel size that fits `pixels` inside this quality's frame, scaled down and never up.
    func pixelSize(fitting pixels: CGSize) -> (width: Int, height: Int) {
        let scale =
            frame.map { long, short in
                min(1, long / max(pixels.width, pixels.height), short / min(pixels.width, pixels.height))
            } ?? 1
        func even(_ length: CGFloat) -> Int { Int(min(length, (length * scale).rounded())) & ~1 }
        return (even(pixels.width), even(pixels.height))
    }

    private var frame: (long: CGFloat, short: CGFloat)? {
        switch self {
        case .original: nil
        case .fullHD: (1920, 1080)
        case .hd: (1280, 720)
        }
    }
}
