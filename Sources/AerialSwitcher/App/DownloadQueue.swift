import AerialCore
import Foundation
import Observation

@MainActor @Observable
final class DownloadQueue {
    struct Progress {
        var index: Int
        var count: Int
        var fraction: Double
        var totalBytes: Int64?
    }

    private(set) var progress: Progress?
    private(set) var failure: FailureMessage?
    private let downloadVideo: (Aerial, @escaping @Sendable (Double) -> Void) async throws -> Void
    private let fetchDownloadSize: ([Aerial]) async -> Int64
    private var downloadTask: Task<Void, Never>?
    private var downloadID = UUID()

    init(downloadVideo: @escaping (Aerial, @escaping @Sendable (Double) -> Void) async throws -> Void,
         fetchDownloadSize: @escaping ([Aerial]) async -> Int64) {
        self.downloadVideo = downloadVideo
        self.fetchDownloadSize = fetchDownloadSize
    }

    func start(_ missing: [Aerial], finished: @escaping @MainActor () -> Void) {
        guard downloadTask == nil else { return }
        guard !missing.isEmpty else {
            failure = nil
            return
        }
        failure = nil
        let id = UUID()
        downloadID = id
        progress = Progress(index: 0, count: missing.count, fraction: 0)
        downloadTask = Task {
            let total = await fetchDownloadSize(missing)
            if downloadID == id { progress?.totalBytes = total }

            var errorMessage: FailureMessage?
            for (index, aerial) in missing.enumerated() {
                guard downloadID == id else { return }
                progress?.index = index
                progress?.fraction = 0
                do {
                    try await downloadVideo(aerial) { fraction in
                        Task { @MainActor in
                            guard self.downloadID == id else { return }
                            self.progress?.fraction = fraction
                        }
                    }
                } catch {
                    errorMessage = .two("Downloading %1$@ failed: %2$@", aerial.label, error.localizedDescription)
                    break
                }
            }

            guard downloadID == id else { return }
            downloadTask = nil
            progress = nil
            failure = errorMessage
            finished()
        }
    }

    func cancel() {
        downloadTask?.cancel()
        downloadTask = nil
        progress = nil
        downloadID = UUID()
        failure = nil
    }
}
