import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class AppViewModel {
    private static let photoPermissionDeniedMessage = "사진 접근 권한이 없어 새 여행을 가져올 수 없어요."

    var authorizationStatus: PhotoAccessStatus = .notDetermined
    var analysisState: AnalysisState = .idle
    var records: [HikeRecord] = []
    var analysisSummary: AnalysisSummary?
    var isUpdatingAlbum = false
    var albumUpdateMessage: String?
    var albumUpdateError: String?
    var imageLoadProgress: AnalysisProgressCount?
    var expansionSnapshot: MountainExpansionSnapshot = .empty
    var pendingHikeCandidates: [HikeCandidateExperimentItem] = []
    var autoArchivedCandidateCount = 0

    @ObservationIgnored private let recordRepository: HikeRecordRepository
    @ObservationIgnored private let photoService: PhotoLibraryServicing
    @ObservationIgnored private let groupingService: any HikePhotoGrouping
    @ObservationIgnored private let expansionService: SantagoExpansionServicing
    @ObservationIgnored private let representativePhotoSelector: RepresentativePhotoSelecting
    @ObservationIgnored private let imageCache: AlbumImageCaching
    @ObservationIgnored private let backgroundExecution: BackgroundExecutionManaging
    @ObservationIgnored private let completionNotifier: AlbumCompletionNotifying
    @ObservationIgnored private let albumImageLoader: any AlbumImageLoading
    @ObservationIgnored private let albumPhotoMapLoader: any AlbumPhotoMapLoading
    @ObservationIgnored private let photoAlbumExportUseCase: any PhotoAlbumExportingUseCase
    @ObservationIgnored private let fullImageMemoryCache = NSCache<NSString, UIImage>()
    @ObservationIgnored private let groupingGap: TimeInterval

    init(
        recordRepository: HikeRecordRepository,
        photoService: PhotoLibraryServicing,
        albumExporter: PhotoAlbumExporting? = nil,
        groupingService: any HikePhotoGrouping,
        expansionService: SantagoExpansionServicing,
        representativePhotoSelector: RepresentativePhotoSelecting? = nil,
        imageCache: AlbumImageCaching? = nil,
        backgroundExecution: BackgroundExecutionManaging? = nil,
        completionNotifier: AlbumCompletionNotifying? = nil
    ) {
        let resolvedAlbumExporter = albumExporter ?? NoOpPhotoAlbumExporter()
        let resolvedImageCache = imageCache ?? NoOpAlbumImageCache()

        self.recordRepository = recordRepository
        self.photoService = photoService
        self.groupingService = groupingService
        self.expansionService = expansionService
        self.representativePhotoSelector = representativePhotoSelector
            ?? MetadataOnlyRepresentativePhotoSelector()
        self.imageCache = resolvedImageCache
        self.backgroundExecution = backgroundExecution ?? NoOpBackgroundExecutionManager()
        self.completionNotifier = completionNotifier ?? NoOpAlbumCompletionNotificationService()
        fullImageMemoryCache.countLimit = 18
        albumImageLoader = DefaultAlbumImageLoader(
            imageCache: resolvedImageCache,
            photoService: photoService,
            fullImageMemoryCache: fullImageMemoryCache
        )
        albumPhotoMapLoader = DefaultAlbumPhotoMapLoader(photoService: photoService)
        photoAlbumExportUseCase = DefaultPhotoAlbumExportUseCase(albumExporter: resolvedAlbumExporter)
        groupingGap = groupingService.groupingGap
    }

    func cachedPreviewImage(for localIdentifier: String) -> UIImage? {
        albumImageLoader.cachedPreviewImage(for: localIdentifier)
    }

    func cachedFullImage(for localIdentifier: String) -> UIImage? {
        albumImageLoader.cachedFullImage(for: localIdentifier)
    }

    func bootstrap() async {
        await bootstrap(shouldAutoUpdateAlbum: true)
    }

    func bootstrap(shouldAutoUpdateAlbum: Bool) async {
        authorizationStatus = photoService.currentAuthorizationStatus()
        loadStoredState()
        clearPendingCandidatesForBoundaryOnlyExtraction()
        await refreshExpansionSnapshot()

        if !records.isEmpty {
            if authorizationStatus.allowsRead, !imageCache.pendingImageCacheIdentifiers().isEmpty {
                await resumePendingImageCaching(showFullScreenProgress: true)
            } else {
                analysisState = .ready
            }
            return
        }

        if authorizationStatus.allowsRead {
            guard shouldAutoUpdateAlbum else {
                analysisState = .needsPermission
                return
            }

            await updateAlbum(showFullScreenProgress: true)
        } else if records.isEmpty {
            analysisState = shouldAutoUpdateAlbum ? .ready : .needsPermission
        } else {
            analysisState = .ready
        }
    }

    func requestPermissionAndAnalyze() async {
        await requestPermissionAndUpdateAlbum()
    }

    func requestPermissionAndUpdateAlbum() async {
        let status = await photoService.requestAuthorization()
        authorizationStatus = status

        guard status.allowsRead else {
            analysisState = .ready
            return
        }

        await updateAlbum(showFullScreenProgress: true)
    }

    func reanalyze() async {
        await updateAlbum()
    }

    func updateAlbum() async {
        guard !isUpdatingAlbum else {
            return
        }

        authorizationStatus = photoService.currentAuthorizationStatus()

        if authorizationStatus == .notDetermined {
            await requestPermissionAndUpdateAlbum()
            return
        }

        guard authorizationStatus.allowsRead else {
            albumUpdateError = Self.photoPermissionDeniedMessage
            analysisState = .ready
            return
        }

        await updateAlbum(showFullScreenProgress: true)
    }

    func refreshPhotoAuthorizationStatus() {
        let refreshedStatus = photoService.currentAuthorizationStatus()
        guard refreshedStatus != authorizationStatus else {
            return
        }

        authorizationStatus = refreshedStatus

        guard refreshedStatus.allowsRead else {
            return
        }

        if albumUpdateError == Self.photoPermissionDeniedMessage {
            albumUpdateError = nil
        }

        if analysisState == .needsPermission {
            analysisState = records.isEmpty ? .empty : .ready
        }
    }

    func thumbnail(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        await albumImageLoader.thumbnail(for: localIdentifier, targetSize: targetSize)
    }

    func fullImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        await albumImageLoader.fullImage(for: localIdentifier, targetSize: targetSize)
    }

    func photoMapItems(for record: HikeRecord) async -> [AlbumPhotoMapItem] {
        await albumPhotoMapLoader.photoMapItems(for: record)
    }

    func photoMetadata(for localIdentifiers: [String]) async -> [PhotoMetadata] {
        await photoService.fetchPhotoMetadata(for: localIdentifiers)
    }

    func extractExperimentalHikeCandidates() async throws -> HikeCandidateExperimentResult {
        authorizationStatus = photoService.currentAuthorizationStatus()

        if authorizationStatus == .notDetermined {
            authorizationStatus = await photoService.requestAuthorization()
        }

        guard authorizationStatus.allowsRead else {
            throw HikeCandidateExperimentError.photoPermissionDenied
        }

        let photos = await photoService.fetchPhotoMetadata()
        let result = groupingService.group(photos)
        let candidates = HikeCandidateExperimentScorer.score(
            records: result.records,
            photos: photos
        )

        return HikeCandidateExperimentResult(
            totalPhotoCount: photos.count,
            matchedPhotoCount: result.matchedPhotoCount,
            generatedRecordCount: result.records.count,
            analyzedAt: .now,
            candidates: candidates
        )
    }

    func guide(for mountain: Mountain) -> MountainGuide? {
        expansionSnapshot.guide(for: mountain)
    }

    func exportToPhotoAlbum(record: HikeRecord) async throws -> PhotoAlbumExportOutcome {
        try await photoAlbumExportUseCase.exportToPhotoAlbum(record: record)
    }

    func moveRecordToTrash(_ record: HikeRecord) throws {
        let update = try recordRepository.moveRecordToTrash(record, groupingGap: groupingGap)
        records = update?.records ?? records.filter { $0.id != record.id }
        analysisSummary = update?.summary ?? analysisSummary
    }

    func loadTrashedRecords() throws -> [TrashedHikeRecord] {
        try recordRepository.loadTrashedRecords()
    }

    func restoreTrashedRecord(_ record: TrashedHikeRecord) async throws {
        try recordRepository.restoreTrashedRecord(record)
        await updateAlbum()
    }

    var canBrowseAlbumDuringUpdate: Bool {
        isUpdatingAlbum && !records.isEmpty
    }

    private func updateAlbum(showFullScreenProgress: Bool) async {
        isUpdatingAlbum = true
        albumUpdateError = nil
        imageLoadProgress = nil
        albumUpdateMessage = "사진첩을 확인하는 중이에요"

        if showFullScreenProgress {
            analysisState = .analyzing("사진 속 날짜와 위치를 읽는 중이에요")
        }

        await Task.yield()

        let photos = await photoService.fetchPhotoMetadata()

        albumUpdateMessage = "등록된 산 바운더리 안의 사진을 앨범에 더하는 중이에요"

        if showFullScreenProgress {
            analysisState = .analyzing("등록된 산 바운더리 안의 사진을 앨범에 더하는 중이에요")
        }

        let result = groupingService.group(photos)
        let boundaryMatchedRecords = result.records

        albumUpdateMessage = "새 산행 앨범을 정리하는 중이에요"

        if showFullScreenProgress {
            analysisState = .analyzing("새 산행 앨범을 정리하는 중이에요")
        }

        let refinedRecords = await representativePhotoSelector.refineCoverPhotos(
            for: boundaryMatchedRecords
        )

        do {
            let mergedRecords = try mergeStoredState(
                with: refinedRecords,
                observedPhotoIDs: Set(photos.map(\.id))
            )
            let albumPhotoIDs = mergedRecords.flatMap(\.photoLocalIdentifiers)
            let summary = AnalysisSummary(
                totalPhotoCount: photos.count,
                photosWithoutLocationCount: result.photosWithoutLocationCount,
                photosWithoutDateCount: result.photosWithoutDateCount,
                matchedPhotoCount: result.matchedPhotoCount,
                generatedRecordCount: mergedRecords.count,
                analyzedAt: .now
            )

            try replaceStoredSummary(summary)
            try recordRepository.replacePendingCandidateRecords([])
            records = mergedRecords
            analysisSummary = summary
            pendingHikeCandidates = []
            autoArchivedCandidateCount = 0
            await refreshExpansionSnapshot()

            albumUpdateMessage = "iCloud에서 앨범 미리보기를 불러오는 중이에요"
            if showFullScreenProgress {
                analysisState = .analyzing("iCloud에서 앨범 미리보기를 불러오는 중이에요")
            }

            // Previous behavior:
            // let cachedAlbumPhotoIDs = await cacheAlbumImages(for: albumPhotoIDs)
            let cacheResult = await cacheAlbumImagesUntilComplete(
                for: albumPhotoIDs,
                showFullScreenProgress: showFullScreenProgress
            )

            albumUpdateMessage = "앨범 미리보기를 저장하는 중이에요"
            if showFullScreenProgress {
                analysisState = .analyzing("앨범 미리보기를 저장하는 중이에요")
            }
            imageCache.removeImages(excluding: Set(albumPhotoIDs))

            if cacheResult.isComplete {
                await notifyAlbumPreparationCompletedIfNeeded(
                    albumCount: mergedRecords.count,
                    photoLocalIdentifiers: cacheResult.localIdentifiers
                )
                // Previous behavior: analysisState = mergedRecords.isEmpty ? .empty : .ready
                analysisState = mergedRecords.isEmpty ? .empty : .ready
            } else {
                albumUpdateMessage = "남은 앨범 미리보기를 이어서 준비해야 해요."
                if showFullScreenProgress {
                    analysisState = .analyzing("남은 앨범 미리보기를 이어서 준비해야 해요.")
                }
            }
        } catch {
            let message = "앨범을 업데이트하지 못했어요. \(error.localizedDescription)"
            if records.isEmpty {
                analysisState = .failed(message)
            } else {
                albumUpdateError = message
                analysisState = .ready
            }
        }

        albumUpdateMessage = nil
        imageLoadProgress = nil
        isUpdatingAlbum = false
    }

    func acceptPendingHikeCandidate(
        _ item: HikeCandidateExperimentItem,
        selectedPhotoIDs: Set<String>
    ) async throws {
        let orderedPhotoIDs = item.record.photoLocalIdentifiers.filter { selectedPhotoIDs.contains($0) }
        guard !orderedPhotoIDs.isEmpty else {
            return
        }

        let selectedPhotos = item.photos.filter { selectedPhotoIDs.contains($0.id) }
        let dates = selectedPhotos.compactMap(\.creationDate)
        let record = HikeRecord(
            id: item.record.id,
            mountain: item.record.mountain,
            startDate: dates.min() ?? item.record.startDate,
            endDate: dates.max() ?? item.record.endDate,
            photoLocalIdentifiers: orderedPhotoIDs,
            coverPhotoID: orderedPhotoIDs.first ?? item.record.coverPhotoID,
            characterAssetName: item.record.characterAssetName
        )
        let refinedRecords = await representativePhotoSelector.refineCoverPhotos(for: [record])
        let mergedRecords = try mergeStoredState(
            with: refinedRecords,
            observedPhotoIDs: Set(orderedPhotoIDs)
        )

        records = mergedRecords
        if let summary = analysisSummary {
            let updatedSummary = AnalysisSummary(
                totalPhotoCount: summary.totalPhotoCount,
                photosWithoutLocationCount: summary.photosWithoutLocationCount,
                photosWithoutDateCount: summary.photosWithoutDateCount,
                matchedPhotoCount: summary.matchedPhotoCount,
                generatedRecordCount: mergedRecords.count,
                analyzedAt: summary.analyzedAt
            )
            try replaceStoredSummary(updatedSummary)
            analysisSummary = updatedSummary
        }
        try recordRepository.removePendingCandidateRecord(id: item.id)
        pendingHikeCandidates.removeAll { $0.id == item.id }
        await refreshExpansionSnapshot()
    }

    func archivePendingHikeCandidate(_ item: HikeCandidateExperimentItem) throws {
        let insertedCount = try recordRepository.storeHiddenRecords([item.record], groupingGap: groupingGap)
        try recordRepository.removePendingCandidateRecord(id: item.id)
        autoArchivedCandidateCount += insertedCount
        pendingHikeCandidates.removeAll { $0.id == item.id }
    }

    private func cacheAlbumImagesUntilComplete(
        for localIdentifiers: [String],
        showFullScreenProgress: Bool
    ) async -> AlbumImageCacheResult {
        var result = await cacheAlbumImages(for: localIdentifiers)

        while !result.isComplete, !Task.isCancelled {
            let retryMessage = "남은 앨범 미리보기를 다시 불러오는 중이에요"
            albumUpdateMessage = retryMessage
            if showFullScreenProgress {
                analysisState = .analyzing(retryMessage)
            }

            try? await Task.sleep(for: .seconds(2))
            result = await cacheAlbumImages(for: localIdentifiers)
        }

        return result
    }

    private func cacheAlbumImages(for localIdentifiers: [String]) async -> AlbumImageCacheResult {
        await completionNotifier.prepareForAlbumPreparationCompletionNotification()

        let backgroundTask = backgroundExecution.beginTask(
            named: "Santago Album Preview Cache"
        ) { [weak self] in
            self?.albumUpdateMessage = "시스템이 백그라운드 작업을 잠시 정리하고 있어요. 다시 열면 이어서 준비해요."
        }
        backgroundTask.updateTitle(
            "앨범 미리보기 준비 중",
            subtitle: "\(localIdentifiers.count)장의 사진을 불러오는 중이에요"
        )
        defer {
            backgroundTask.end()
        }

        return await imageCache.cacheImages(
            for: localIdentifiers,
            targetSize: CGSize(width: 512, height: 512)
        ) { [weak self] progress in
            self?.imageLoadProgress = progress
            backgroundTask.updateProgress(
                completedCount: progress.completedCount,
                totalCount: progress.totalCount
            )
            backgroundTask.updateTitle(
                "앨범 미리보기 준비 중",
                subtitle: "\(progress.completedCount)/\(progress.totalCount)장 저장 중"
            )
        }
    }

    private func resumePendingImageCaching(showFullScreenProgress: Bool) async {
        let pendingIdentifiers = imageCache.pendingImageCacheIdentifiers()
        guard !pendingIdentifiers.isEmpty else {
            analysisState = records.isEmpty ? .empty : .ready
            return
        }

        isUpdatingAlbum = true
        albumUpdateError = nil
        imageLoadProgress = nil
        albumUpdateMessage = "iCloud에서 앨범 미리보기를 이어서 불러오는 중이에요"

        if showFullScreenProgress {
            analysisState = .analyzing("iCloud에서 앨범 미리보기를 이어서 불러오는 중이에요")
        }

        await Task.yield()

            // Previous behavior:
            // let cachedPendingIdentifiers = await cacheAlbumImages(for: pendingIdentifiers)
            let cacheResult = await cacheAlbumImagesUntilComplete(
                for: pendingIdentifiers,
                showFullScreenProgress: showFullScreenProgress
            )

        albumUpdateMessage = "앨범 미리보기를 저장하는 중이에요"
        if showFullScreenProgress {
            analysisState = .analyzing("앨범 미리보기를 저장하는 중이에요")
        }
        if cacheResult.isComplete {
            await notifyAlbumPreparationCompletedIfNeeded(
                albumCount: records.count,
                photoLocalIdentifiers: cacheResult.localIdentifiers
            )
        }

        albumUpdateMessage = nil
        imageLoadProgress = nil
        isUpdatingAlbum = false
        if cacheResult.isComplete {
            // Previous behavior: analysisState = records.isEmpty ? .empty : .ready
            analysisState = records.isEmpty ? .empty : .ready
        } else if showFullScreenProgress {
            analysisState = .analyzing("남은 앨범 미리보기를 이어서 준비해야 해요.")
        }
    }

    private func notifyAlbumPreparationCompletedIfNeeded(
        albumCount: Int,
        photoLocalIdentifiers: [String]
    ) async {
        guard imageCache.pendingImageCacheIdentifiers().isEmpty else {
            return
        }

        let photoCount = Set(photoLocalIdentifiers).count
        guard albumCount > 0 || photoCount > 0 else {
            return
        }

        await completionNotifier.notifyAlbumPreparationCompleted(
            albumCount: albumCount,
            photoCount: photoCount
        )
    }

    private func refreshExpansionSnapshot() async {
        expansionSnapshot = await expansionService.snapshot(for: records)
    }

    private func loadStoredState() {
        do {
            records = try recordRepository.loadRecords()
            analysisSummary = try recordRepository.loadSummary()
        } catch {
            records = []
            analysisSummary = nil
        }
    }

    private func clearPendingCandidatesForBoundaryOnlyExtraction() {
        pendingHikeCandidates = []
        autoArchivedCandidateCount = 0
        try? recordRepository.replacePendingCandidateRecords([])
    }

    private func restorePendingCandidates() async {
        guard authorizationStatus.allowsRead else {
            return
        }

        do {
            let candidateRecords = try recordRepository.loadPendingCandidateRecords()
            guard !candidateRecords.isEmpty else {
                pendingHikeCandidates = []
                return
            }

            let localIdentifiers = candidateRecords.flatMap(\.photoLocalIdentifiers)
            let photos = await photoService.fetchPhotoMetadata(for: localIdentifiers)
            let hiddenRecords = (try? recordRepository.loadTrashedRecords()) ?? []
            let candidates = HikeCandidateExperimentScorer.score(
                records: candidateRecords,
                photos: photos
            )
            let visibleCandidates = candidates.filter { item in
                !overlapsExistingActiveRecord(item.record)
                    && !overlapsHiddenRecord(item.record, hiddenRecords: hiddenRecords)
            }

            pendingHikeCandidates = visibleCandidates
            if visibleCandidates.count != candidateRecords.count {
                try? recordRepository.replacePendingCandidateRecords(visibleCandidates.map(\.record))
            }
        } catch {
            pendingHikeCandidates = []
        }
    }

    private func replaceStoredSummary(_ summary: AnalysisSummary) throws {
        try recordRepository.replaceSummary(summary)
    }

    private func mergeStoredState(
        with incomingRecords: [HikeRecord],
        observedPhotoIDs: Set<String>
    ) throws -> [HikeRecord] {
        try recordRepository.mergeRecords(
            with: incomingRecords,
            observedPhotoIDs: observedPhotoIDs,
            groupingGap: groupingGap
        )
    }

    private func overlapsExistingActiveRecord(_ record: HikeRecord) -> Bool {
        records.contains { existingRecord in
            guard existingRecord.mountain.albumGroupingID == record.mountain.albumGroupingID else {
                return false
            }

            let existingPhotoIDs = Set(existingRecord.photoLocalIdentifiers)
            let recordPhotoIDs = Set(record.photoLocalIdentifiers)
            if !existingPhotoIDs.isEmpty, !recordPhotoIDs.isEmpty, !existingPhotoIDs.isDisjoint(with: recordPhotoIDs) {
                return true
            }

            return record.startDate <= existingRecord.endDate.addingTimeInterval(groupingGap)
                && existingRecord.startDate <= record.endDate.addingTimeInterval(groupingGap)
        }
    }

    private func overlapsHiddenRecord(_ record: HikeRecord, hiddenRecords: [TrashedHikeRecord]) -> Bool {
        let recordPhotoIDs = Set(record.photoLocalIdentifiers)

        return hiddenRecords.contains { hiddenRecord in
            guard hiddenRecord.mountainID == record.mountain.id
                    || hiddenRecord.mountainID == record.mountain.albumGroupingID else {
                return false
            }

            let hiddenPhotoIDs = Set(hiddenRecord.photoLocalIdentifiers)
            if !recordPhotoIDs.isEmpty, !hiddenPhotoIDs.isEmpty, !recordPhotoIDs.isDisjoint(with: hiddenPhotoIDs) {
                return true
            }

            return record.startDate <= hiddenRecord.endDate.addingTimeInterval(groupingGap)
                && hiddenRecord.startDate <= record.endDate.addingTimeInterval(groupingGap)
        }
    }

}

typealias HikeLibraryModel = AppViewModel

extension AppViewModel: AlbumBootstrapping {}
extension AppViewModel: AlbumUpdating {}
extension AppViewModel: PendingAlbumCacheResuming {}
extension AppViewModel: HikeRecordDeleting {}
extension AppViewModel: HiddenAlbumManaging {}
extension AppViewModel: PhotoAlbumExportingUseCase {}
extension AppViewModel: AlbumPhotoMapLoading {}
extension AppViewModel: MountainGuideLoading {}
extension AppViewModel: AlbumImageLoading {}

extension AppViewModel {
    static func preview(state: AnalysisState) -> AppViewModel {
        let mountains = MountainStore.fallbackMountains
        let model = AppViewModel(
            recordRepository: PreviewHikeRecordRepository(),
            photoService: PreviewPhotoLibraryService(),
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: mountains)),
            expansionService: StaticSantagoExpansionService(mountains: mountains)
        )

        model.records = [
            HikeRecord(
                id: UUID(),
                mountain: mountains[0],
                startDate: Date(timeIntervalSinceNow: -172_800),
                endDate: Date(timeIntervalSinceNow: -129_600),
                photoLocalIdentifiers: ["preview-1", "preview-2", "preview-3", "preview-4", "preview-5"],
                coverPhotoID: "preview-1",
                characterAssetName: mountains[0].characterAssetName
            ),
            HikeRecord(
                id: UUID(),
                mountain: mountains[2],
                startDate: Date(timeIntervalSinceNow: -1_209_600),
                endDate: Date(timeIntervalSinceNow: -1_123_200),
                photoLocalIdentifiers: ["preview-6", "preview-7", "preview-8", "preview-9", "preview-10", "preview-11"],
                coverPhotoID: "preview-6",
                characterAssetName: mountains[2].characterAssetName
            ),
            HikeRecord(
                id: UUID(),
                mountain: mountains[1],
                startDate: Date(timeIntervalSinceNow: -3_715_200),
                endDate: Date(timeIntervalSinceNow: -3_715_200),
                photoLocalIdentifiers: ["preview-12", "preview-13", "preview-14", "preview-15"],
                coverPhotoID: "preview-12",
                characterAssetName: mountains[1].characterAssetName
            )
        ]
        model.analysisSummary = AnalysisSummary(
            totalPhotoCount: 84,
            photosWithoutLocationCount: 12,
            photosWithoutDateCount: 0,
            matchedPhotoCount: 32,
            generatedRecordCount: 3,
            analyzedAt: .now
        )
        model.expansionSnapshot = StaticSantagoExpansionService(mountains: mountains).makeSnapshot(for: model.records)
        model.analysisState = state
        return model
    }
}

private struct PreviewPhotoLibraryService: PhotoLibraryServicing {
    func currentAuthorizationStatus() -> PhotoAccessStatus { .authorized }
    func requestAuthorization() async -> PhotoAccessStatus { .authorized }
    func fetchPhotoMetadata() async -> [PhotoMetadata] { [] }
    func fetchPhotoMetadata(for localIdentifiers: [String]) async -> [PhotoMetadata] { [] }
    func requestImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? { nil }
    func requestAspectFitImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? { nil }
}

private final class PreviewHikeRecordRepository: HikeRecordRepository {
    private var storedRecords: [HikeRecord] = []
    private var storedSummary: AnalysisSummary?
    private var trashedRecords: [TrashedHikeRecord] = []
    private var pendingCandidateRecords: [HikeRecord] = []

    func loadRecords() throws -> [HikeRecord] {
        storedRecords
    }

    func loadSummary() throws -> AnalysisSummary? {
        storedSummary
    }

    func replaceSummary(_ summary: AnalysisSummary) throws {
        storedSummary = summary
    }

    func mergeRecords(
        with incomingRecords: [HikeRecord],
        observedPhotoIDs: Set<String>,
        groupingGap: TimeInterval
    ) throws -> [HikeRecord] {
        storedRecords = incomingRecords
        return incomingRecords
    }

    func moveRecordToTrash(_ record: HikeRecord, groupingGap: TimeInterval) throws -> AnalysisSummaryUpdate? {
        storedRecords.removeAll { $0.id == record.id }
        trashedRecords.append(TrashedHikeRecord(record: record))
        return AnalysisSummaryUpdate(records: storedRecords, summary: storedSummary)
    }

    @discardableResult
    func storeHiddenRecords(_ records: [HikeRecord], groupingGap: TimeInterval) throws -> Int {
        var insertedCount = 0

        for record in records where !trashedRecords.contains(where: { $0.mountainID == record.mountain.id }) {
            trashedRecords.append(TrashedHikeRecord(record: record))
            insertedCount += 1
        }

        return insertedCount
    }

    func loadTrashedRecords() throws -> [TrashedHikeRecord] {
        trashedRecords.sorted { $0.deletedAt > $1.deletedAt }
    }

    func restoreTrashedRecord(_ record: TrashedHikeRecord) throws {
        trashedRecords.removeAll { $0.id == record.id }
    }

    func loadPendingCandidateRecords() throws -> [HikeRecord] {
        pendingCandidateRecords
    }

    func replacePendingCandidateRecords(_ records: [HikeRecord]) throws {
        pendingCandidateRecords = records
    }

    func removePendingCandidateRecord(id: UUID) throws {
        pendingCandidateRecords.removeAll { $0.id == id }
    }
}
