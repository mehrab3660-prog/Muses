import AVFoundation
import CoreMedia

/// Pulls the audio out of any video or audio file and writes it as 44.1 kHz, 16-bit stereo PCM (CAF),
/// streaming buffer by buffer so long clips never sit in memory whole.
enum AudioExtractor {
    static let sampleRate: Double = 44_100

    static func extract(from source: URL, to destination: URL, progress: @escaping (Double) -> Void) async throws -> Double {
        let asset = AVURLAsset(url: source)
        let tracks: [AVAssetTrack]
        do {
            tracks = try await asset.loadTracks(withMediaType: .audio)
        } catch {
            throw AppError.unsupported
        }
        guard !tracks.isEmpty else { throw AppError.noAudioTrack }
        let duration = (try? await asset.load(.duration).seconds) ?? 0

        let reader: AVAssetReader
        do {
            reader = try AVAssetReader(asset: asset)
        } catch {
            throw AppError.readFailed
        }

        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let output = AVAssetReaderAudioMixOutput(audioTracks: tracks, audioSettings: settings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw AppError.unsupported }
        reader.add(output)
        guard reader.startReading() else { throw AppError.readFailed }

        guard let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: sampleRate, channels: 2, interleaved: true) else {
            throw AppError.readFailed
        }
        try? FileManager.default.removeItem(at: destination)
        let outFile = try AVAudioFile(forWriting: destination, settings: settings, commonFormat: .pcmFormatInt16, interleaved: true)

        var frames: Int64 = 0
        let bytesPerFrame = 4
        while let sampleBuffer = output.copyNextSampleBuffer() {
            if Task.isCancelled {
                reader.cancelReading()
                outFile.close()
                throw CancellationError()
            }
            guard let block = CMSampleBufferGetDataBuffer(sampleBuffer) else { continue }
            let byteCount = CMBlockBufferGetDataLength(block)
            let frameCount = AVAudioFrameCount(byteCount / bytesPerFrame)
            guard frameCount > 0,
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
                  let dst = buffer.mutableAudioBufferList.pointee.mBuffers.mData
            else { continue }
            buffer.frameLength = frameCount
            let status = CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: Int(frameCount) * bytesPerFrame, destination: dst)
            guard status == kCMBlockBufferNoErr else { continue }
            try outFile.write(from: buffer)
            frames += Int64(frameCount)
            if duration > 0 {
                progress(min(1, Double(frames) / sampleRate / duration))
            }
        }
        outFile.close()
        if reader.status == .failed { throw AppError.readFailed }
        guard frames > 0 else { throw AppError.emptyAudio }
        return Double(frames) / sampleRate
    }
}
