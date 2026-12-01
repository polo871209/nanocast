import AVFoundation
import AppKit
import ScreenCaptureKit
import Testing

@testable import Nanocast

@Suite("Screen Recording Quality")
struct ScreenRecordingQualityTests {
    static let retina5K = CGSize(width: 5120, height: 2880)

    @Test(arguments: [
        (ScreenRecordingQuality.original, retina5K, 5120, 2880),
        (.fullHD, retina5K, 1920, 1080),
        (.hd, retina5K, 1280, 720),
        (.fullHD, CGSize(width: 3024, height: 1964), 1662, 1080),
        (.fullHD, CGSize(width: 1200, height: 3000), 768, 1920),
        (.hd, CGSize(width: 641, height: 401), 640, 400)
    ])
    func eachQualityFitsItsFrameKeepsEvenSizesAndNeverScalesUp(
        _ quality: ScreenRecordingQuality, _ area: CGSize, _ width: Int, _ height: Int
    ) {
        #expect(quality.pixelSize(fitting: area) == (width, height))
    }
}

@MainActor
@Suite(
    "Screen Recording",
    .serialized,
    .enabled("needs the Screen Recording grant") { CGPreflightScreenCaptureAccess() },
    .enabled("needs a display to capture, so not while the screen is locked") {
        try await !SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true).displays.isEmpty
    })
final class ScreenRecordingTests {
    private let scratch: ScratchDirectory
    private var folder: URL { scratch.url }

    init() throws {
        scratch = try ScratchDirectory("recording")
    }

    @Test func aOneSecondRecordingEndsAfterStopAndKeepsItsLength() async throws {
        let full = try await record("full", stoppingAfter: .seconds(1))
        #expect(full.ended)
        #expect(full.duration > full.recordedFor - 0.1, "got \(full.duration)s of \(full.recordedFor)s")
        #expect(full.audioTracks == 0, "a recording without audio has no audio track")
    }

    @Test func systemAudioLandsInOneAudioTrack() async throws {
        let sound = try await record(
            "system-audio", stoppingAfter: .seconds(1),
            options: ScreenRecordingOptions(capturesSystemAudio: true, showsClicks: true))
        #expect(sound.ended)
        #expect(sound.audioTracks == 1)
    }

    @Test func aStopThatDropsTheLastSecondsKeepsTheRest() async throws {
        let cut = try await record("cut", stoppingAfter: .seconds(1), droppingLast: 0.4)
        #expect(abs((cut.keptDuration ?? 0) - (cut.recordedFor - 0.4)) < 0.1)
    }

    @Test func aStopTheMomentRecordingStartsStillSavesAPlayableFile() async throws {
        let onStart = try await record("on-start", stoppingOnStart: true)
        #expect(onStart.ended)
        #expect(onStart.duration > 0)
    }

    @Test func pausedPartsJoinIntoOneTrackAndATrimmedPartJoinsTrimmed() async throws {
        let before = try await record("part-0", stoppingAfter: .milliseconds(700))
        try await Task.sleep(for: .milliseconds(400))
        let after = try await record("part-1", stoppingAfter: .milliseconds(700))
        let parts = ["part-0", "part-1"].map { folder.appending(path: "\($0).mov", directoryHint: .notDirectory) }
        let joined = folder.appending(path: "joined.mov", directoryHint: .notDirectory)
        try await RecordingJoinService.join(parts.map { .init(url: $0) }, into: joined, as: .mov)
        let asset = AVURLAsset(url: joined)
        let duration = try await asset.load(.duration).seconds
        #expect(abs(duration - (before.duration + after.duration)) < 0.05)
        #expect(try await asset.loadTracks(withMediaType: .video).count == 1)

        let trimmed = folder.appending(path: "trimmed.mov", directoryHint: .notDirectory)
        try await RecordingJoinService.join(
            [.init(url: parts[0], keptDuration: 0.3), .init(url: parts[1])], into: trimmed, as: .mov)
        let trimmedDuration = try await AVURLAsset(url: trimmed).load(.duration).seconds
        #expect(abs(trimmedDuration - (0.3 + after.duration)) < 0.05)

        let single = folder.appending(path: "single.mov", directoryHint: .notDirectory)
        try await RecordingJoinService.join([.init(url: parts[0])], into: single, as: .mov)
        #expect(FileManager.default.fileExists(atPath: single.path))
        #expect(!FileManager.default.fileExists(atPath: parts[0].path), "a single part moves into place")
    }

    @Test func onlyTheWindowsTheCallerNamesAreRecordedAndAWindowInPlaceLeavesOutOneAboveIt() async throws {
        let marker = try Self.panel(at: CGRect(x: 40, y: 40, width: 80, height: 80), .red, level: .screenSaver)
        try await Task.sleep(for: .milliseconds(300))
        let shown = try await record(
            "own-window-shown", stoppingAfter: .seconds(1), showing: [CGWindowID(marker.windowNumber)])
        let hidden = try await record("own-window-hidden", stoppingAfter: .seconds(1))
        #expect(shown.isRed(at: Self.markerCenter))
        #expect(!hidden.isRed(at: Self.markerCenter), "the process's other windows stay out")

        let target = try Self.panel(at: Self.recordedRect, .blue, level: .floating)
        let cover = try Self.panel(at: CGRect(x: 200, y: 40, width: 80, height: 80), .yellow, level: .screenSaver)
        try await Task.sleep(for: .milliseconds(300))
        let inPlace = try await record(
            "window-in-place", stoppingAfter: .seconds(1), showing: [CGWindowID(marker.windowNumber)],
            window: CGWindowID(target.windowNumber))
        for panel in [marker, target, cover] { panel.orderOut(nil) }
        #expect(inPlace.isRed(at: Self.markerCenter))
        #expect(inPlace.isBlue(at: CGPoint(x: 240, y: 80)))
    }

    @Test(arguments: Array(stride(from: 0, through: 300, by: 20)) + Array(stride(from: 30, through: 60, by: 2)))
    func aStopRightAfterTheStartEitherCancelsOrSavesAPlayableFile(_ delay: Int) async throws {
        let result = try await record("after-\(delay)", stoppingAfter: .milliseconds(delay))
        #expect(result.ended)
        #expect(result.cancelled || result.duration > 0)
    }

    struct Outcome {
        var ended = false
        var cancelled = false
        var duration = 0.0
        var recordedFor = 0.0
        var audioTracks = 0
        var keptDuration: TimeInterval?
        var frame: CGImage?

        func isRed(at point: CGPoint) -> Bool {
            guard let pixel = color(at: point) else { return false }
            return pixel[0] > 200 && pixel[1] < 60 && pixel[2] < 60
        }

        func isBlue(at point: CGPoint) -> Bool {
            guard let pixel = color(at: point) else { return false }
            return pixel[0] < 60 && pixel[1] < 60 && pixel[2] > 200
        }

        private func color(at point: CGPoint) -> [UInt8]? {
            guard let frame, let sRGB = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
            var pixel = [UInt8](repeating: 0, count: 4)
            guard
                let context = CGContext(
                    data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: sRGB,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return nil }
            let width = Double(frame.width)
            let height = Double(frame.height)
            let x = point.x / ScreenRecordingTests.recordedRect.width
            let y = point.y / ScreenRecordingTests.recordedRect.height
            context.draw(frame, in: CGRect(x: -x * width, y: -(1 - y) * height, width: width, height: height))
            return pixel
        }
    }

    nonisolated static let recordedRect = CGRect(x: 0, y: 0, width: 320, height: 200)
    static let markerCenter = CGPoint(x: 80, y: 80)

    func record(
        _ name: String, stoppingAfter delay: Duration = .zero, droppingLast dropped: TimeInterval? = nil,
        stoppingOnStart: Bool = false,
        options: ScreenRecordingOptions = ScreenRecordingOptions(), showing ownWindows: [CGWindowID] = [],
        window: CGWindowID? = nil
    ) async throws -> Outcome {
        let display = CGMainDisplayID()
        let source: ScreenRecordingRunner.Source =
            if let window {
                .windowInPlace(id: window, display: display, rect: Self.recordedRect, pixelWidth: 640, pixelHeight: 400)
            } else {
                .area(display: display, rect: Self.recordedRect, pixelWidth: 640, pixelHeight: 400)
            }
        let url = folder.appending(path: "\(name).mov", directoryHint: .notDirectory)
        weak var stoppable: ScreenRecordingRunner?
        var startedAt: ContinuousClock.Instant?
        let runner = ScreenRecordingRunner {
            startedAt = .now
            if stoppingOnStart { stoppable?.stop() }
        }
        stoppable = runner
        var result = Outcome()
        let recording = Task {
            do {
                try await runner.record(source, with: options, showing: ownWindows, to: url, as: .mov)
            } catch is CancellationError {
                result.cancelled = true
            }
            result.ended = true
        }
        if !stoppingOnStart {
            try await Task.sleep(for: delay)
            if let dropped { runner.stop(droppingAfter: Date.now.addingTimeInterval(-dropped)) } else { runner.stop() }
            if let startedAt {
                let elapsed = startedAt.duration(to: .now).components
                result.recordedFor = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
            }
        }
        for _ in 0..<150 where !result.ended {
            try await Task.sleep(for: .milliseconds(20))
        }
        guard result.ended else {
            recording.cancel()
            return result
        }
        try await recording.value
        result.keptDuration = runner.keptDuration
        if !result.cancelled {
            let asset = AVURLAsset(url: url)
            result.duration = try await asset.load(.duration).seconds
            result.audioTracks = try await asset.loadTracks(withMediaType: .audio).count
            result.frame = try await AVAssetImageGenerator(asset: asset)
                .image(at: CMTime(seconds: 0.5, preferredTimescale: 600)).image
        }
        return result
    }

    static func panel(at rect: CGRect, _ color: NSColor, level: NSWindow.Level) throws -> NSPanel {
        let screen = try #require(NSScreen.screens.first { $0.frame.origin == .zero })
        let panel = NSPanel(
            contentRect: CGRect(
                x: rect.minX, y: screen.frame.maxY - rect.maxY, width: rect.width, height: rect.height),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = level
        panel.backgroundColor = color.usingColorSpace(.sRGB)
        panel.orderFrontRegardless()
        panel.display()
        return panel
    }

}
