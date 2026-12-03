import AVFoundation
import Foundation
import Spleeter

enum SplitMode: String, CaseIterable, Identifiable {
    case full
    case two
    case four

    var id: String { rawValue }

    var title: String {
        switch self {
        case .full: "کل آهنگ"
        case .two: "خواننده / موزیک"
        case .four: "۴ بخش"
        }
    }

    var detail: String {
        switch self {
        case .full: "صدای کامل کلیپ، بدون تفکیک"
        case .two: "صدای خواننده و موزیک بی‌کلام"
        case .four: "خواننده، درامز، بیس و سایر سازها"
        }
    }

    var modelName: String {
        switch self {
        case .full: ""
        case .two: "Spleeter2Model"
        case .four: "Spleeter4Model"
        }
    }

    /// Stem kinds in the model's output order.
    var stems: [StemKind] {
        switch self {
        case .full: [.song]
        case .two: [.vocals, .instruments]
        case .four: [.vocals, .drums, .bass, .other]
        }
    }
}

enum StemKind: String, CaseIterable {
    case song, vocals, instruments, drums, bass, other

    var title: String {
        switch self {
        case .song: "آهنگ کامل"
        case .vocals: "خواننده"
        case .instruments: "موزیک (بی‌کلام)"
        case .drums: "درامز"
        case .bass: "بیس"
        case .other: "سایر سازها"
        }
    }

    var fileTag: String {
        switch self {
        case .song: "آهنگ"
        case .vocals: "خواننده"
        case .instruments: "موزیک"
        case .drums: "درامز"
        case .bass: "بیس"
        case .other: "سایر"
        }
    }

    var symbol: String {
        switch self {
        case .song: "music.note"
        case .vocals: "music.mic"
        case .instruments: "pianokeys"
        case .drums: "circle.hexagongrid.fill"
        case .bass: "guitars.fill"
        case .other: "music.note.list"
        }
    }

    static func from(fileName: String) -> StemKind? {
        let base = (fileName as NSString).deletingPathExtension
        return allCases.first { base.hasSuffix(" - " + $0.fileTag) }
    }
}

/// Writes one stem as a 16-bit stereo WAV, one window at a time.
final class StemWriter {
    private let file: AVAudioFile
    private let format: AVAudioFormat

    init(url: URL) throws {
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: AudioExtractor.sampleRate,
            AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        try? FileManager.default.removeItem(at: url)
        file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        format = file.processingFormat
    }

    func append(_ samples: StereoValues<[Float]>) throws {
        let count = min(samples.left.count, samples.right.count)
        guard count > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let channels = buffer.floatChannelData
        else { return }
        buffer.frameLength = AVAudioFrameCount(count)
        for (index, values) in [samples.left, samples.right].enumerated() {
            let dst = channels[index]
            for i in 0 ..< count {
                dst[i] = max(-1, min(1, values[i]))
            }
        }
        try file.write(from: buffer)
    }

    func close() {
        file.close()
    }
}

enum SeparationEngine {
    /// Separates the 44.1 kHz stereo file at `input` into the stems of `mode`, written to `outputs`
    /// (same order as `mode.stems`). Reads and separates one model window at a time.
    static func run(
        mode: SplitMode,
        input: URL,
        outputs: [URL],
        progress: @escaping (Int, Int) -> Void
    ) async throws {
        guard let modelURL = Bundle.main.url(forResource: mode.modelName, withExtension: "mlmodelc") else {
            throw AppError.modelMissing
        }
        switch mode {
        case .full:
            return
        case .two:
            let separator = try AudioSeparator2(modelURL: modelURL)
            try await separate(with: separator, input: input, outputs: outputs, progress: progress)
        case .four:
            let separator = try AudioSeparator4(modelURL: modelURL)
            try await separate(with: separator, input: input, outputs: outputs, progress: progress)
        }
    }

    private static func separate<S: AudioSeparatorProtocol>(
        with separator: S,
        input: URL,
        outputs: [URL],
        progress: @escaping (Int, Int) -> Void
    ) async throws {
        let file = try AudioFile(forReading: input)
        let length = file.length
        guard length > 0 else { throw AppError.emptyAudio }
        let window = max(1, separator.windowLength)
        let total = (length + window - 1) / window

        let writers = try outputs.map { try StemWriter(url: $0) }
        defer { writers.forEach { $0.close() } }

        progress(0, total)
        var position = 0
        var index = 0
        while position < length {
            try Task.checkCancellation()
            let range = position ..< min(position + window, length)
            let chunk = try file.readStereoSamples(in: range)
            for try await (result, _) in separator.separateStereo(chunk) {
                if let result {
                    for (writer, stem) in zip(writers, result.values) {
                        try writer.append(stem)
                    }
                }
            }
            try Task.checkCancellation()
            position += window
            index += 1
            progress(index, total)
        }
    }
}

enum FullSongExporter {
    /// Exports the clip's whole audio track (singer + music together) as an AAC .m4a file.
    static func export(from source: URL, to destination: URL) async throws {
        let asset = AVURLAsset(url: source)
        try? FileManager.default.removeItem(at: destination)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw AppError.unsupported
        }
        session.outputURL = destination
        session.outputFileType = .m4a
        await withTaskCancellationHandler {
            await session.export()
        } onCancel: {
            session.cancelExport()
        }
        try Task.checkCancellation()
        if session.status != .completed {
            throw session.error ?? AppError.readFailed
        }
    }
}
