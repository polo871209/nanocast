import AVFoundation

enum RecordingJoinService {
    struct Segment: Sendable {
        let url: URL
        var keptDuration: TimeInterval?
    }

    @concurrent
    static func join(_ segments: [Segment], into url: URL, as format: ScreenRecordingFormat) async throws {
        if segments.count == 1, segments[0].keptDuration == nil {
            return try FileManager.default.moveItem(at: segments[0].url, to: url)
        }
        let movie = AVMutableComposition()
        for segment in segments {
            let asset = AVURLAsset(url: segment.url)
            let duration = try await asset.load(.duration)
            let kept = segment.keptDuration.map {
                CMTimeMinimum(duration, CMTime(seconds: $0, preferredTimescale: duration.timescale))
            }
            try await movie.insertTimeRange(
                CMTimeRange(start: .zero, duration: kept ?? duration), of: asset, at: movie.duration)
        }
        guard let export = AVAssetExportSession(asset: movie, presetName: AVAssetExportPresetPassthrough) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try await export.export(to: url, as: format.fileType)
    }
}
