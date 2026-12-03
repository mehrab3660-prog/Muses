import AVFoundation
import PhotosUI
import SwiftUI
import UIKit

struct SourceClip: Equatable {
    let url: URL
    let name: String
    let isVideo: Bool
    var duration: Double?
}

enum SplitPhase: Equatable {
    case idle
    case preparing
    case extracting(Double)
    case loadingModel
    case separating(current: Int, total: Int)
    case finished(SplitSession)
    case failed(String)
}

@MainActor
final class SplitViewModel: ObservableObject {
    @Published var source: SourceClip?
    @Published var mode: SplitMode = .full
    @Published var phase: SplitPhase = .idle
    @Published var sessions: [SplitSession] = []
    @Published var isLoadingSource = false

    private var task: Task<Void, Never>?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    var isBusy: Bool {
        switch phase {
        case .preparing, .extracting, .loadingModel, .separating: true
        default: false
        }
    }

    init() {
        refreshLibrary()
    }

    func refreshLibrary() {
        sessions = Library.sessions()
    }

    // MARK: picking

    func loadPhotoItem(_ item: PhotosPickerItem) {
        isLoadingSource = true
        phase = .idle
        Task {
            defer { isLoadingSource = false }
            do {
                guard let movie = try await item.loadTransferable(type: MovieFile.self) else {
                    phase = .failed("ویدیو از گالری خوانده نشد. اگر در iCloud است، صبر کنید دانلود شود و دوباره انتخاب کنید.")
                    return
                }
                let name = "ویدیو " + Persian.date(Date())
                await setSource(url: movie.url, name: name, isVideo: true)
            } catch {
                phase = .failed("ویدیو از گالری خوانده نشد: \(error.localizedDescription)")
            }
        }
    }

    func loadFile(_ result: Result<URL, Error>) {
        switch result {
        case let .failure(error):
            phase = .failed(AppError.friendly(error))
        case let .success(url):
            importExternal(url: url)
        }
    }

    func importExternal(url: URL) {
        guard !isBusy else { return }
        isLoadingSource = true
        phase = .idle
        Task {
            defer { isLoadingSource = false }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let dest = Library.workDirectory.appendingPathComponent("file-\(UUID().uuidString).\(url.pathExtension)")
            do {
                try await Task.detached {
                    var coordError: NSError?
                    var copyError: Error?
                    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordError) { readURL in
                        do { try FileManager.default.copyItem(at: readURL, to: dest) } catch { copyError = error }
                    }
                    if let e = coordError ?? copyError { throw e }
                }.value
            } catch {
                phase = .failed(AppError.copyFailed.errorDescription ?? "")
                return
            }
            let type = UTType(filenameExtension: url.pathExtension)
            let isVideo = type?.conforms(to: .movie) ?? false
            await setSource(url: dest, name: url.deletingPathExtension().lastPathComponent, isVideo: isVideo)
        }
    }

    private func setSource(url: URL, name: String, isVideo: Bool) async {
        if let old = source?.url, old != url { try? FileManager.default.removeItem(at: old) }
        var clip = SourceClip(url: url, name: name, isVideo: isVideo, duration: nil)
        let asset = AVURLAsset(url: url)
        if let d = try? await asset.load(.duration).seconds, d.isFinite, d > 0 { clip.duration = d }
        let audio = (try? await asset.loadTracks(withMediaType: .audio)) ?? []
        if audio.isEmpty {
            try? FileManager.default.removeItem(at: url)
            source = nil
            phase = .failed(AppError.noAudioTrack.errorDescription ?? "")
            return
        }
        source = clip
        phase = .idle
    }

    func clearSource() {
        if let url = source?.url { try? FileManager.default.removeItem(at: url) }
        source = nil
        phase = .idle
    }

    // MARK: separating

    func start() {
        guard let source, !isBusy else { return }
        let mode = mode
        phase = .preparing
        UIApplication.shared.isIdleTimerDisabled = true
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "separate") { [weak self] in
            Task { @MainActor in self?.endBackground() }
        }

        if mode == .full {
            task = Task {
                var folder: URL?
                do {
                    phase = .extracting(0)
                    let sessionFolder = try Library.newSessionFolder(base: source.name)
                    folder = sessionFolder
                    let out = sessionFolder.appendingPathComponent("\(Library.safeName(source.name)) - \(StemKind.song.fileTag).m4a")
                    try await FullSongExporter.export(from: source.url, to: out)
                    refreshLibrary()
                    if let session = Library.load(folder: sessionFolder) {
                        phase = .finished(session)
                    } else {
                        phase = .failed(AppError.emptyAudio.errorDescription ?? "")
                    }
                } catch {
                    if let folder { try? FileManager.default.removeItem(at: folder) }
                    refreshLibrary()
                    if error is CancellationError || Task.isCancelled {
                        phase = .idle
                    } else {
                        phase = .failed(AppError.friendly(error))
                    }
                }
                endBackground()
            }
            return
        }

        task = Task {
            let pcmURL = Library.workDirectory.appendingPathComponent("input-\(UUID().uuidString).caf")
            var folder: URL?
            do {
                _ = try await Task.detached(priority: .userInitiated) {
                    try await AudioExtractor.extract(from: source.url, to: pcmURL) { fraction in
                        Task { @MainActor in
                            if case .extracting = self.phase { self.phase = .extracting(fraction) }
                            else if case .preparing = self.phase { self.phase = .extracting(fraction) }
                        }
                    }
                }.value
                try Task.checkCancellation()

                phase = .loadingModel
                let sessionFolder = try Library.newSessionFolder(base: source.name)
                folder = sessionFolder
                let outputs = mode.stems.map { Library.stemURL(in: sessionFolder, base: source.name, kind: $0) }

                let work = Task.detached(priority: .userInitiated) {
                    try await SeparationEngine.run(mode: mode, input: pcmURL, outputs: outputs) { current, total in
                        Task { @MainActor in self.phase = .separating(current: current, total: total) }
                    }
                }
                try await withTaskCancellationHandler {
                    try await work.value
                } onCancel: {
                    work.cancel()
                }
                try Task.checkCancellation()

                try? FileManager.default.removeItem(at: pcmURL)
                refreshLibrary()
                if let session = Library.load(folder: sessionFolder) {
                    phase = .finished(session)
                } else {
                    phase = .failed(AppError.emptyAudio.errorDescription ?? "")
                }
            } catch {
                try? FileManager.default.removeItem(at: pcmURL)
                if let folder { try? FileManager.default.removeItem(at: folder) }
                refreshLibrary()
                if error is CancellationError || Task.isCancelled {
                    phase = .idle
                } else {
                    phase = .failed(AppError.friendly(error))
                }
            }
            endBackground()
        }
    }

    func cancel() {
        task?.cancel()
    }

    private func endBackground() {
        UIApplication.shared.isIdleTimerDisabled = false
        if backgroundTask != .invalid {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
    }

    func delete(_ session: SplitSession) {
        Library.delete(session)
        if case let .finished(current) = phase, current.id == session.id { phase = .idle }
        refreshLibrary()
    }
}
