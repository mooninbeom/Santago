import CoreGraphics
import Foundation
import UIKit

@MainActor
protocol PhotoLibraryServicing {
    func currentAuthorizationStatus() -> PhotoAccessStatus
    func requestAuthorization() async -> PhotoAccessStatus
    func fetchPhotoMetadata() async -> [PhotoMetadata]
    func fetchPhotoMetadata(for localIdentifiers: [String]) async -> [PhotoMetadata]
    func requestImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage?
    func requestAspectFitImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage?
}

@MainActor
protocol AlbumImageCaching {
    func cachedImage(for localIdentifier: String) -> UIImage?
    func pendingImageCacheIdentifiers() -> [String]
    @discardableResult
    func cacheImages(
        for localIdentifiers: [String],
        targetSize: CGSize,
        progress: @escaping (AnalysisProgressCount) -> Void
    ) async -> AlbumImageCacheResult
    func removeImages(excluding localIdentifiers: Set<String>)
}

struct AlbumImageCacheResult {
    let localIdentifiers: [String]
    let completedCount: Int
    let totalCount: Int
    let pendingIdentifiers: [String]

    var isComplete: Bool {
        pendingIdentifiers.isEmpty && completedCount == totalCount
    }
}

protocol RepresentativePhotoSelecting {
    func refineCoverPhotos(for records: [HikeRecord]) async -> [HikeRecord]
}

@MainActor
protocol PhotoAlbumExporting {
    func exportAlbum(record: HikeRecord) async throws -> PhotoAlbumExportOutcome
}

@MainActor
protocol AlbumCompletionNotifying {
    @discardableResult
    func prepareForAlbumPreparationCompletionNotification() async -> Bool
    func notifyAlbumPreparationCompleted(albumCount: Int, photoCount: Int) async
}

protocol SantagoExpansionServicing {
    func snapshot(for records: [HikeRecord]) async -> MountainExpansionSnapshot
}

protocol HikePhotoGrouping {
    var groupingGap: TimeInterval { get }

    func group(_ photos: [PhotoMetadata]) -> HikeGroupingResult
}

@MainActor
protocol BackgroundExecutionManaging {
    func beginTask(
        named name: String,
        onExpiration: @escaping () -> Void
    ) -> BackgroundExecutionToken
}

@MainActor
final class BackgroundExecutionToken {
    private var endAction: ((Bool) -> Void)?
    private let progressAction: (Int, Int) -> Void
    private let titleAction: (String, String) -> Void

    init(
        endAction: @escaping () -> Void,
        progressAction: @escaping (Int, Int) -> Void = { _, _ in },
        titleAction: @escaping (String, String) -> Void = { _, _ in }
    ) {
        self.endAction = { _ in endAction() }
        self.progressAction = progressAction
        self.titleAction = titleAction
    }

    init(
        endAction: @escaping (Bool) -> Void,
        progressAction: @escaping (Int, Int) -> Void = { _, _ in },
        titleAction: @escaping (String, String) -> Void = { _, _ in }
    ) {
        self.endAction = endAction
        self.progressAction = progressAction
        self.titleAction = titleAction
    }

    func updateProgress(completedCount: Int, totalCount: Int) {
        progressAction(completedCount, totalCount)
    }

    func updateTitle(_ title: String, subtitle: String) {
        titleAction(title, subtitle)
    }

    func end(success: Bool = true) {
        guard let endAction else {
            return
        }

        self.endAction = nil
        endAction(success)
    }
}

@MainActor
protocol AlbumBootstrapping {
    func bootstrap() async
    func requestPermissionAndAnalyze() async
}

@MainActor
protocol AlbumUpdating {
    var isUpdatingAlbum: Bool { get }
    var albumUpdateMessage: String? { get }
    var albumUpdateError: String? { get }
    var imageLoadProgress: AnalysisProgressCount? { get }

    func updateAlbum() async
}

@MainActor
protocol PendingAlbumCacheResuming {
    var canBrowseAlbumDuringUpdate: Bool { get }
}

@MainActor
protocol HikeRecordDeleting {
    func moveRecordToTrash(_ record: HikeRecord) throws
}

@MainActor
protocol HiddenAlbumManaging {
    func loadTrashedRecords() throws -> [TrashedHikeRecord]
    func restoreTrashedRecord(_ record: TrashedHikeRecord) async throws
}

@MainActor
protocol PhotoAlbumExportingUseCase {
    func exportToPhotoAlbum(record: HikeRecord) async throws -> PhotoAlbumExportOutcome
}

@MainActor
protocol AlbumPhotoMapLoading {
    func photoMapItems(for record: HikeRecord) async -> [AlbumPhotoMapItem]
}

@MainActor
protocol MountainGuideLoading {
    var expansionSnapshot: MountainExpansionSnapshot { get }

    func guide(for mountain: Mountain) -> MountainGuide?
}

@MainActor
protocol AlbumImageLoading {
    func cachedPreviewImage(for localIdentifier: String) -> UIImage?
    func cachedFullImage(for localIdentifier: String) -> UIImage?
    func thumbnail(for localIdentifier: String, targetSize: CGSize) async -> UIImage?
    func fullImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage?
}

protocol MountainSearchHistoryRepository {
    func loadRecentGuideIDs() -> [String]
    func saveRecentGuideIDs(_ guideIDs: [String])
}
