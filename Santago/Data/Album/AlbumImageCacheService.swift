import Foundation
import UIKit

@MainActor
final class DiskAlbumImageCache: AlbumImageCaching {
    private static let cacheDirectoryName = "SantagoAlbumImageCache"
    private static let maxConcurrentImageRequests = 6

    private let photoService: PhotoLibraryServicing
    private let fileManager: FileManager
    private let cacheDirectoryURL: URL
    private var checkpointURL: URL {
        cacheDirectoryURL.appendingPathComponent("album-image-cache-checkpoint.json")
    }

    init(
        photoService: PhotoLibraryServicing,
        fileManager: FileManager = .default,
        cacheDirectoryURL: URL? = nil
    ) {
        self.photoService = photoService
        self.fileManager = fileManager

        if let cacheDirectoryURL {
            self.cacheDirectoryURL = cacheDirectoryURL
        } else {
            self.cacheDirectoryURL = Self.defaultCacheDirectoryURL(fileManager: fileManager)
        }

        try? fileManager.createDirectory(
            at: self.cacheDirectoryURL,
            withIntermediateDirectories: true
        )
        excludeCacheDirectoryFromBackupIfPossible()
    }

    func cachedImage(for localIdentifier: String) -> UIImage? {
        guard !localIdentifier.isEmpty else {
            return nil
        }

        return UIImage(contentsOfFile: cacheURL(for: localIdentifier).path)
    }

    func pendingImageCacheIdentifiers() -> [String] {
        guard let checkpoint = loadCheckpoint() else {
            return []
        }

        let checkpointIdentifiers = checkpoint.localIdentifiers.uniqued()
        let pendingIdentifiers = checkpointIdentifiers.filter { !hasCachedImage(for: $0) }

        if pendingIdentifiers.isEmpty {
            removeCheckpoint()
        }

        return pendingIdentifiers.isEmpty ? [] : checkpointIdentifiers
    }

    @discardableResult
    func cacheImages(
        for localIdentifiers: [String],
        targetSize: CGSize,
        progress: @escaping (AnalysisProgressCount) -> Void
    ) async -> AlbumImageCacheResult {
        let uniqueIdentifiers = localIdentifiers.uniqued()
        let totalCount = uniqueIdentifiers.count
        guard totalCount > 0 else {
            progress(AnalysisProgressCount(completedCount: 0, totalCount: 0))
            removeCheckpoint()
            return AlbumImageCacheResult(
                localIdentifiers: [],
                completedCount: 0,
                totalCount: 0,
                pendingIdentifiers: []
            )
        }

        saveCheckpoint(for: uniqueIdentifiers)

        var completedCount = uniqueIdentifiers.filter { hasCachedImage(for: $0) }.count
        progress(AnalysisProgressCount(completedCount: completedCount, totalCount: totalCount))

        if completedCount == totalCount {
            removeCheckpoint()
            progress(AnalysisProgressCount(completedCount: totalCount, totalCount: totalCount))
            return AlbumImageCacheResult(
                localIdentifiers: uniqueIdentifiers,
                completedCount: totalCount,
                totalCount: totalCount,
                pendingIdentifiers: []
            )
        }

        var pendingIdentifierIterator = uniqueIdentifiers.filter { !hasCachedImage(for: $0) }.makeIterator()
        await withTaskGroup(of: Bool.self) { group in
            var activeTaskCount = 0

            func enqueueNextRequest() {
                guard !Task.isCancelled, let identifier = pendingIdentifierIterator.next() else {
                    return
                }

                activeTaskCount += 1
                group.addTask { [weak self] in
                    guard let self else {
                        return false
                    }

                    return await self.cacheImage(for: identifier, targetSize: targetSize)
                }
            }

            for _ in 0..<Self.maxConcurrentImageRequests {
                enqueueNextRequest()
            }

            while activeTaskCount > 0, let didCacheImage = await group.next() {
                activeTaskCount -= 1

                if didCacheImage {
                    completedCount += 1
                }

                let visibleCompletedCount = min(completedCount, max(totalCount - 1, 0))
                progress(AnalysisProgressCount(completedCount: visibleCompletedCount, totalCount: totalCount))
                enqueueNextRequest()
            }
        }

        let pendingIdentifiers = uniqueIdentifiers.filter { !hasCachedImage(for: $0) }
        let finalCompletedCount = totalCount - pendingIdentifiers.count

        if pendingIdentifiers.isEmpty {
            removeCheckpoint()
            progress(AnalysisProgressCount(completedCount: totalCount, totalCount: totalCount))
        } else {
            saveCheckpoint(for: uniqueIdentifiers)
            progress(AnalysisProgressCount(completedCount: finalCompletedCount, totalCount: totalCount))
        }

        return AlbumImageCacheResult(
            localIdentifiers: uniqueIdentifiers,
            completedCount: finalCompletedCount,
            totalCount: totalCount,
            pendingIdentifiers: pendingIdentifiers
        )
    }

    func removeImages(excluding localIdentifiers: Set<String>) {
        guard let fileURLs = try? fileManager.contentsOfDirectory(
            at: cacheDirectoryURL,
            includingPropertiesForKeys: nil
        ) else {
            return
        }

        let retainedFilenames = Set(localIdentifiers.map { cacheFilename(for: $0) })
        for fileURL in fileURLs
            where fileURL.lastPathComponent != checkpointURL.lastPathComponent
                && !retainedFilenames.contains(fileURL.lastPathComponent) {
            try? fileManager.removeItem(at: fileURL)
        }
    }

    private func hasCachedImage(for localIdentifier: String) -> Bool {
        cachedImage(for: localIdentifier) != nil
    }

    private func cacheImage(for localIdentifier: String, targetSize: CGSize) async -> Bool {
        guard !Task.isCancelled else {
            return false
        }

        if hasCachedImage(for: localIdentifier) {
            return true
        }

        guard let image = await photoService.requestImage(for: localIdentifier, targetSize: targetSize) else {
            return false
        }

        return store(image, for: localIdentifier)
    }

    private func store(_ image: UIImage, for localIdentifier: String) -> Bool {
        guard let data = image.jpegData(compressionQuality: 0.84) else {
            return false
        }

        do {
            try data.write(to: cacheURL(for: localIdentifier), options: [.atomic])
            return hasCachedImage(for: localIdentifier)
        } catch {
            return false
        }
    }

    private func cacheURL(for localIdentifier: String) -> URL {
        cacheDirectoryURL.appendingPathComponent(cacheFilename(for: localIdentifier))
    }

    private static func defaultCacheDirectoryURL(fileManager: FileManager) -> URL {
        let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return baseURL.appendingPathComponent(cacheDirectoryName, isDirectory: true)
    }

    private func excludeCacheDirectoryFromBackupIfPossible() {
        var cacheDirectoryURL = cacheDirectoryURL
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        try? cacheDirectoryURL.setResourceValues(resourceValues)
    }

    private func cacheFilename(for localIdentifier: String) -> String {
        let encoded = Data(localIdentifier.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "=", with: "")
        return "\(encoded).jpg"
    }

    private func saveCheckpoint(for localIdentifiers: [String]) {
        let checkpoint = AlbumImageCacheCheckpoint(
            localIdentifiers: localIdentifiers.uniqued(),
            updatedAt: .now
        )

        guard let data = try? JSONEncoder().encode(checkpoint) else {
            return
        }

        try? data.write(to: checkpointURL, options: [.atomic])
    }

    private func loadCheckpoint() -> AlbumImageCacheCheckpoint? {
        guard let data = try? Data(contentsOf: checkpointURL) else {
            return nil
        }

        return try? JSONDecoder().decode(AlbumImageCacheCheckpoint.self, from: data)
    }

    private func removeCheckpoint() {
        try? fileManager.removeItem(at: checkpointURL)
    }
}

@MainActor
struct NoOpAlbumImageCache: AlbumImageCaching {
    func cachedImage(for localIdentifier: String) -> UIImage? {
        nil
    }

    func pendingImageCacheIdentifiers() -> [String] {
        []
    }

    @discardableResult
    func cacheImages(
        for localIdentifiers: [String],
        targetSize: CGSize,
        progress: @escaping (AnalysisProgressCount) -> Void
    ) async -> AlbumImageCacheResult {
        let uniqueIdentifiers = localIdentifiers.uniqued()
        progress(AnalysisProgressCount(
            completedCount: uniqueIdentifiers.count,
            totalCount: uniqueIdentifiers.count
        ))

        return AlbumImageCacheResult(
            localIdentifiers: uniqueIdentifiers,
            completedCount: uniqueIdentifiers.count,
            totalCount: uniqueIdentifiers.count,
            pendingIdentifiers: []
        )
    }

    func removeImages(excluding localIdentifiers: Set<String>) {}
}

private struct AlbumImageCacheCheckpoint: Codable {
    let localIdentifiers: [String]
    let updatedAt: Date
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
