import AVFoundation

/// Saves one frame every two seconds and plays them back at 30 a second.
/// `add` is called on the camera's queue only.
final class TimeLapse: @unchecked Sendable {
    static let framesPerSecond: Int32 = 30
    /// Seconds of drawing that each frame stands for.
    static let secondsPerFrame = 2.0

    let file: URL
    private let interval: Double
    private let clock: () -> Double
    private var writer: AVAssetWriter?
    private var input: AVAssetWriterInput?
    private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var nextAt = 0.0
    private var count: Int64 = 0
    private var hasFailed = false
    /// Called once if the video can't go on, for example when the phone is full.
    private let onFailure: @Sendable () -> Void

    init(file: URL, interval: Double = TimeLapse.secondsPerFrame, clock: @escaping () -> Double = { CMClockGetTime(CMClockGetHostTimeClock()).seconds }, onFailure: @escaping @Sendable () -> Void) {
        (self.file, self.interval, self.clock, self.onFailure) = (file, interval, clock, onFailure)
    }

    func add(_ pixels: CVPixelBuffer) {
        guard !hasFailed, clock() >= nextAt else { return }
        nextAt = clock() + interval
        do {
            if writer == nil { try begin(width: CVPixelBufferGetWidth(pixels), height: CVPixelBufferGetHeight(pixels)) }
            guard let input, let adaptor, input.isReadyForMoreMediaData else { return }
            guard adaptor.append(pixels, withPresentationTime: CMTime(value: count, timescale: Self.framesPerSecond)) else { throw CocoaError(.fileWriteUnknown) }
            count += 1
        } catch {
            hasFailed = true
            onFailure()
        }
    }

    private func begin(width: Int, height: Int) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: file)
        let shrink = min(1, 1080 / Double(min(width, height)))
        let writer = try AVAssetWriter(outputURL: file, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(Double(width) * shrink) & ~1,
            AVVideoHeightKey: Int(Double(height) * shrink) & ~1,
            AVVideoScalingModeKey: AVVideoScalingModeResizeAspectFill,
        ])
        input.expectsMediaDataInRealTime = true
        guard writer.canAdd(input) else { throw CocoaError(.fileWriteUnknown) }
        writer.add(input)
        adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)
        self.writer = writer
        self.input = input
    }

    /// Nil when nothing was recorded.
    func finish() async -> URL? {
        guard let writer, !hasFailed, count > 0 else { return nil }
        input?.markAsFinished()
        await writer.finishWriting()
        return writer.status == .completed ? file : nil
    }

    /// Joins the stretches of a drawing that was made in more than one sitting.
    static func join(_ clips: [URL], into file: URL) async -> URL? {
        guard clips.count > 1 else { return clips.first }
        let film = AVMutableComposition()
        guard let track = film.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { return clips.last }
        for clip in clips {
            let asset = AVURLAsset(url: clip)
            guard let source = try? await asset.loadTracks(withMediaType: .video).first, let length = try? await asset.load(.duration) else { continue }
            try? track.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: source, at: film.duration)
        }
        try? FileManager.default.removeItem(at: file)
        guard let export = AVAssetExportSession(asset: film, presetName: AVAssetExportPresetHighestQuality) else { return clips.last }
        do { try await export.export(to: file, as: .mov) } catch { return clips.last }
        return file
    }

    /// How long someone drew, for a film of this many seconds. A started minute counts as a whole one.
    static func minutesOfDrawing(in film: Double) -> Int {
        let frames = (film * Double(framesPerSecond)).rounded()
        return max(1, Int((frames * secondsPerFrame / 60).rounded(.up)))
    }

    static func seconds(of film: URL) async -> Double {
        (try? await AVURLAsset(url: film).load(.duration).seconds) ?? 0
    }
}
