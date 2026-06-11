import SwiftData
import UIKit
import XCTest
@testable import Santago

@MainActor
final class PersistenceTests: XCTestCase {
    func testAlbumUpdateDoesNotDuplicateExistingRecords() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let photos = Self.makeAutoReadyPhotos(mountain: mountain, identifiers: ["one", "two"])
        let photoService = FakePhotoLibraryService(photos: photos)
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        )

        await model.updateAlbum()
        await model.updateAlbum()

        let storedRecords = try container.mainContext.fetch(FetchDescriptor<StoredHikeRecord>())
        let summaries = try container.mainContext.fetch(FetchDescriptor<StoredAnalysisSummary>())

        XCTAssertEqual(storedRecords.count, 1)
        XCTAssertEqual(summaries.count, 1)
        XCTAssertEqual(model.records.count, 1)
    }

    func testDefaultAlbumUpdateDoesNotRequestImagesForRepresentativeAnalysis() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let photos = Self.makeAutoReadyPhotos(mountain: mountain, identifiers: ["one", "two"])
        let photoService = FakePhotoLibraryService(photos: photos)
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        )

        await model.updateAlbum()

        XCTAssertEqual(model.records.count, 1)
        XCTAssertTrue(photoService.requestedImageIDs.isEmpty)
        let record = try XCTUnwrap(model.records.first)
        XCTAssertTrue(record.photoLocalIdentifiers.contains(record.coverPhotoID))
    }

    func testTrashedAlbumDoesNotReturnAfterRefresh() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let photos = Self.makeAutoReadyPhotos(mountain: mountain, identifiers: ["one", "two"])
        let photoService = FakePhotoLibraryService(photos: photos)
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        )

        await model.updateAlbum()
        let record = try XCTUnwrap(model.records.first)

        try model.moveRecordToTrash(record)
        XCTAssertTrue(model.records.isEmpty)
        XCTAssertTrue(try container.mainContext.fetch(FetchDescriptor<StoredHikeRecord>()).isEmpty)
        XCTAssertEqual(try container.mainContext.fetch(FetchDescriptor<StoredTrashedHikeRecord>()).count, 1)

        await model.updateAlbum()

        XCTAssertTrue(model.records.isEmpty)
        XCTAssertTrue(try container.mainContext.fetch(FetchDescriptor<StoredHikeRecord>()).isEmpty)
    }

    func testTrashedAlbumCanBeRestoredAndReturnAfterRefresh() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let photos = Self.makeAutoReadyPhotos(mountain: mountain, identifiers: ["one", "two"])
        let photoService = FakePhotoLibraryService(photos: photos)
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        )

        await model.updateAlbum()
        let record = try XCTUnwrap(model.records.first)
        try model.moveRecordToTrash(record)
        let trashedRecord = try XCTUnwrap(try model.loadTrashedRecords().first)

        try await model.restoreTrashedRecord(trashedRecord)

        XCTAssertEqual(model.records.count, 1)
        XCTAssertTrue(try model.loadTrashedRecords().isEmpty)
        XCTAssertTrue(try container.mainContext.fetch(FetchDescriptor<StoredTrashedHikeRecord>()).isEmpty)
    }

    #if targetEnvironment(simulator)
    func testSimulatorPhotoAlbumExporterCreatesUpdatesAndCancelsWhenUnchanged() async throws {
        let exporter = SimulatorPhotoAlbumExporter()
        let mountain = MountainStore.fallbackMountains[0]
        let startDate = Date(timeIntervalSince1970: 1_700_000_000)
        let firstRecord = HikeRecord(
            id: UUID(),
            mountain: mountain,
            startDate: startDate,
            endDate: startDate,
            photoLocalIdentifiers: ["one", "two"],
            coverPhotoID: "one",
            characterAssetName: mountain.characterAssetName
        )
        let updatedRecord = HikeRecord(
            id: firstRecord.id,
            mountain: mountain,
            startDate: firstRecord.startDate,
            endDate: firstRecord.endDate,
            photoLocalIdentifiers: ["one", "two", "three"],
            coverPhotoID: "one",
            characterAssetName: mountain.characterAssetName
        )
        let title = firstRecord.photoAlbumExportTitle

        let created = try await exporter.exportAlbum(record: firstRecord)
        let unchanged = try await exporter.exportAlbum(record: firstRecord)
        let updated = try await exporter.exportAlbum(record: updatedRecord)

        XCTAssertEqual(created, .created(albumTitle: title, addedCount: 2))
        XCTAssertEqual(unchanged, .alreadyUpToDate(albumTitle: title))
        XCTAssertEqual(updated, .updated(albumTitle: title, addedCount: 1))
    }
    #endif

    func testPhotoMapItemsUsePhotoMetadataAndExcludeMissingLocations() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let startDate = Date(timeIntervalSince1970: 1_700_000_000)
        let photos = [
            PhotoMetadata(id: "one", creationDate: startDate, coordinate: Coordinate(latitude: 36.0, longitude: 128.0)),
            PhotoMetadata(id: "two", creationDate: startDate.addingTimeInterval(60), coordinate: nil),
            PhotoMetadata(id: "three", creationDate: startDate.addingTimeInterval(120), coordinate: Coordinate(latitude: 36.1, longitude: 128.1))
        ]
        let record = HikeRecord(
            id: UUID(),
            mountain: mountain,
            startDate: startDate,
            endDate: startDate,
            photoLocalIdentifiers: ["one", "two", "three"],
            coverPhotoID: "one",
            characterAssetName: mountain.characterAssetName
        )
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: FakePhotoLibraryService(photos: photos),
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        )

        let mapItems = await model.photoMapItems(for: record)

        XCTAssertEqual(mapItems.map(\.id), ["one", "three"])
        XCTAssertEqual(mapItems.map(\.coordinate), [
            Coordinate(latitude: 36.0, longitude: 128.0),
            Coordinate(latitude: 36.1, longitude: 128.1)
        ])
    }

    func testDiskAlbumImageCacheSkipsAlreadyCachedImages() async throws {
        let cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("SantagoAlbumImageCacheTests-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: cacheURL)
        }

        let photoService = FakePhotoLibraryService(
            photos: [],
            image: Self.makeTestImage()
        )
        let cache = DiskAlbumImageCache(
            photoService: photoService,
            cacheDirectoryURL: cacheURL
        )
        var firstProgress: [AnalysisProgressCount] = []

        await cache.cacheImages(
            for: ["one", "two", "one"],
            targetSize: CGSize(width: 512, height: 512)
        ) { progress in
            firstProgress.append(progress)
        }

        XCTAssertEqual(photoService.requestedImageIDs, ["one", "two"])
        XCTAssertEqual(firstProgress.last?.displayText, "2/2")
        XCTAssertNotNil(cache.cachedImage(for: "one"))

        let firstRequestCount = photoService.requestedImageIDs.count
        var secondProgress: [AnalysisProgressCount] = []

        await cache.cacheImages(
            for: ["one", "two", "three"],
            targetSize: CGSize(width: 512, height: 512)
        ) { progress in
            secondProgress.append(progress)
        }

        let secondRunRequests = Array(photoService.requestedImageIDs.dropFirst(firstRequestCount))
        XCTAssertEqual(secondRunRequests, ["three"])
        XCTAssertEqual(secondProgress.first?.displayText, "2/3")
        XCTAssertEqual(secondProgress.last?.displayText, "3/3")
        XCTAssertTrue(cache.pendingImageCacheIdentifiers().isEmpty)
    }

    func testDiskAlbumImageCacheKeepsCheckpointForUncachedImages() async throws {
        let cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("SantagoAlbumImageCacheTests-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: cacheURL)
        }

        let cache = DiskAlbumImageCache(
            photoService: FakePhotoLibraryService(photos: [], image: nil),
            cacheDirectoryURL: cacheURL
        )
        var progressUpdates: [AnalysisProgressCount] = []

        await cache.cacheImages(
            for: ["one", "two"],
            targetSize: CGSize(width: 512, height: 512)
        ) { progress in
            progressUpdates.append(progress)
        }

        XCTAssertEqual(progressUpdates.last?.displayText, "0/2")
        XCTAssertEqual(cache.pendingImageCacheIdentifiers(), ["one", "two"])
    }

    func testDiskAlbumImageCacheRunsUpToSixImageRequestsInParallel() async throws {
        let cacheURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("SantagoAlbumImageCacheTests-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: cacheURL)
        }

        let photoService = MeasuringPhotoLibraryService(image: Self.makeTestImage())
        let cache = DiskAlbumImageCache(
            photoService: photoService,
            cacheDirectoryURL: cacheURL
        )
        let identifiers = (0..<13).map { "photo-\($0)" }
        var progressUpdates: [AnalysisProgressCount] = []

        await cache.cacheImages(
            for: identifiers,
            targetSize: CGSize(width: 512, height: 512)
        ) { progress in
            progressUpdates.append(progress)
        }

        XCTAssertGreaterThan(photoService.maximumConcurrentRequestCount, 1)
        XCTAssertLessThanOrEqual(photoService.maximumConcurrentRequestCount, 6)
        XCTAssertEqual(progressUpdates.last?.displayText, "13/13")
        XCTAssertTrue(cache.pendingImageCacheIdentifiers().isEmpty)
    }

    func testAlbumRecordsBecomeBrowsableBeforeImageCachingFinishes() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let photos = Self.makeAutoReadyPhotos(mountain: mountain, identifiers: ["one", "two"])
        let imageCache = BlockingAlbumImageCache()
        let backgroundExecution = SpyBackgroundExecutionManager()
        let completionNotifier = SpyAlbumCompletionNotifier()
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: FakePhotoLibraryService(photos: photos),
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain])),
            expansionService: StaticSantagoExpansionService(mountains: [mountain]),
            imageCache: imageCache,
            backgroundExecution: backgroundExecution,
            completionNotifier: completionNotifier
        )

        let updateTask = Task {
            await model.updateAlbum()
        }
        await imageCache.waitForStart()

        XCTAssertEqual(model.records.count, 1)
        XCTAssertEqual(model.analysisSummary?.generatedRecordCount, 1)
        XCTAssertTrue(model.canBrowseAlbumDuringUpdate)
        XCTAssertEqual(model.analysisState, .analyzing("iCloud에서 앨범 미리보기를 불러오는 중이에요"))
        XCTAssertEqual(backgroundExecution.startedTaskNames, ["Santago Album Preview Cache"])
        XCTAssertEqual(completionNotifier.prepareCount, 1)
        XCTAssertTrue(completionNotifier.notifications.isEmpty)

        imageCache.finish()
        await updateTask.value

        XCTAssertEqual(model.analysisState, .ready)
        XCTAssertFalse(model.canBrowseAlbumDuringUpdate)
        XCTAssertEqual(backgroundExecution.endedTaskCount, 1)
        XCTAssertEqual(completionNotifier.notifications, [
            AlbumCompletionNotification(albumCount: 1, photoCount: photos.count)
        ])
    }

    func testAlbumUpdateAccumulatesNewTrips() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let firstTripPhotos = Self.makeAutoReadyPhotos(
            mountain: mountain,
            startDate: start,
            prefix: "first-trip"
        )
        let secondTripPhotos = Self.makeAutoReadyPhotos(
            mountain: mountain,
            startDate: start.addingTimeInterval(55 * 60 * 60),
            prefix: "second-trip"
        )
        let photoService = FakePhotoLibraryService(photos: firstTripPhotos)
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        )

        await model.updateAlbum()
        photoService.photos = firstTripPhotos + secondTripPhotos
        await model.updateAlbum()

        let storedRecords = try container.mainContext.fetch(FetchDescriptor<StoredHikeRecord>())

        XCTAssertEqual(storedRecords.count, 2)
        XCTAssertEqual(model.records.count, 2)
    }

    func testAlbumUpdateAddsNewPhotosToExistingTrip() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let initialPhotos = Self.makeAutoReadyPhotos(
            mountain: mountain,
            startDate: start,
            prefix: "existing-trip",
            identifiers: ["first-photo"]
        )
        let addedPhoto = PhotoMetadata(
            id: "second-photo",
            creationDate: start.addingTimeInterval(47 * 60 * 60),
            coordinate: mountain.coordinate
        )
        let photoService = FakePhotoLibraryService(photos: initialPhotos)
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        )

        await model.updateAlbum()
        photoService.photos = initialPhotos + [addedPhoto]
        await model.updateAlbum()

        XCTAssertEqual(model.records.count, 1)
        XCTAssertEqual(Set(model.records[0].photoLocalIdentifiers), Set((initialPhotos + [addedPhoto]).map(\.id)))
    }

    func testBoundaryOnlyAlbumUpdatePromotesNeedsReviewCandidateToAlbum() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[2]
        let photos = Self.makeNeedsReviewPhotos(mountain: mountain)
        let photoService = FakePhotoLibraryService(photos: photos)
        let groupingService = HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        let initialModel = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: groupingService
        )

        await initialModel.updateAlbum()

        XCTAssertEqual(initialModel.records.count, 1)
        XCTAssertTrue(initialModel.pendingHikeCandidates.isEmpty)
        XCTAssertEqual(initialModel.records.first?.photoLocalIdentifiers, photos.map(\.id))
        XCTAssertEqual(initialModel.analysisSummary?.generatedRecordCount, 1)
        XCTAssertEqual(
            try container.mainContext.fetch(FetchDescriptor<StoredPendingHikeCandidateRecord>()).count,
            0
        )

        let restoredModel = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: groupingService
        )
        await restoredModel.bootstrap(shouldAutoUpdateAlbum: false)

        XCTAssertEqual(restoredModel.records.count, 1)
        XCTAssertTrue(restoredModel.pendingHikeCandidates.isEmpty)
        XCTAssertEqual(restoredModel.records.first?.photoLocalIdentifiers, photos.map(\.id))
    }

    func testBootstrapShowsStoredAlbumWithoutStartingBackgroundUpdate() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let storedRecord = HikeRecord(
            id: UUID(),
            mountain: mountain,
            startDate: Date(timeIntervalSince1970: 1_700_000_000),
            endDate: Date(timeIntervalSince1970: 1_700_001_000),
            photoLocalIdentifiers: ["stored-one", "stored-two"],
            coverPhotoID: "stored-one",
            characterAssetName: mountain.characterAssetName
        )
        container.mainContext.insert(StoredHikeRecord(record: storedRecord))
        try container.mainContext.save()

        let photoService = FakePhotoLibraryService(photos: [])
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain])),
            expansionService: StaticSantagoExpansionService(mountains: [mountain])
        )

        await model.bootstrap()

        XCTAssertEqual(model.analysisState, .ready)
        XCTAssertEqual(model.records.count, 1)
        XCTAssertEqual(photoService.fetchCount, 0)
    }

    func testBootstrapResumesPendingImageCacheCheckpoint() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let storedRecord = HikeRecord(
            id: UUID(),
            mountain: mountain,
            startDate: Date(timeIntervalSince1970: 1_700_000_000),
            endDate: Date(timeIntervalSince1970: 1_700_001_000),
            photoLocalIdentifiers: ["stored-one", "stored-two"],
            coverPhotoID: "stored-one",
            characterAssetName: mountain.characterAssetName
        )
        container.mainContext.insert(StoredHikeRecord(record: storedRecord))
        try container.mainContext.save()

        let imageCache = BlockingAlbumImageCache(
            pendingIdentifiers: ["stored-one", "stored-two"]
        )
        let completionNotifier = SpyAlbumCompletionNotifier()
        let model = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: FakePhotoLibraryService(photos: []),
            groupingService: HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain])),
            expansionService: StaticSantagoExpansionService(mountains: [mountain]),
            imageCache: imageCache,
            completionNotifier: completionNotifier
        )

        let bootstrapTask = Task {
            await model.bootstrap()
        }
        await imageCache.waitForStart()

        XCTAssertEqual(model.records.count, 1)
        XCTAssertTrue(model.canBrowseAlbumDuringUpdate)
        XCTAssertEqual(model.analysisState, .analyzing("iCloud에서 앨범 미리보기를 이어서 불러오는 중이에요"))
        XCTAssertEqual(imageCache.receivedIdentifiers, ["stored-one", "stored-two"])

        imageCache.finish()
        await bootstrapTask.value

        XCTAssertEqual(model.analysisState, .ready)
        XCTAssertFalse(model.canBrowseAlbumDuringUpdate)
        XCTAssertEqual(completionNotifier.notifications, [
            AlbumCompletionNotification(albumCount: 1, photoCount: 2)
        ])
    }

    func testBoundaryOnlyAlbumUpdateKeepsSingleBoundaryPhotoAsAlbum() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let photo = PhotoMetadata(
            id: "nearby-cafe-photo",
            creationDate: Date(timeIntervalSince1970: 1_700_000_000),
            coordinate: mountain.coordinate
        )
        let photoService = FakePhotoLibraryService(photos: [photo])
        let groupingService = HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        let initialModel = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: groupingService,
            expansionService: StaticSantagoExpansionService(mountains: [mountain]),
            representativePhotoSelector: PassThroughRepresentativePhotoSelector()
        )

        await initialModel.updateAlbum()

        let storedRecords = try container.mainContext.fetch(FetchDescriptor<StoredHikeRecord>())
        XCTAssertEqual(storedRecords.count, 1)
        XCTAssertEqual(initialModel.records.count, 1)
        XCTAssertEqual(initialModel.records.first?.photoLocalIdentifiers, [photo.id])
        XCTAssertTrue(try initialModel.loadTrashedRecords().isEmpty)
        XCTAssertEqual(initialModel.autoArchivedCandidateCount, 0)
        XCTAssertEqual(initialModel.analysisSummary?.generatedRecordCount, 1)
    }

    func testBoundaryOnlyAlbumUpdateKeepsSparseBoundaryPhotosAsAlbum() async throws {
        let schema = Schema([
            StoredHikeRecord.self,
            StoredAnalysisSummary.self,
            StoredTrashedHikeRecord.self,
            StoredPendingHikeCandidateRecord.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let mountain = MountainStore.fallbackMountains[0]
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let photos = [
            PhotoMetadata(id: "nearby-cafe-photo-1", creationDate: start, coordinate: mountain.coordinate),
            PhotoMetadata(id: "nearby-cafe-photo-2", creationDate: start.addingTimeInterval(5 * 60), coordinate: mountain.coordinate)
        ]
        let photoService = FakePhotoLibraryService(photos: photos)
        let groupingService = HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        let initialModel = HikeLibraryModel(
            modelContext: container.mainContext,
            photoService: photoService,
            groupingService: groupingService,
            expansionService: StaticSantagoExpansionService(mountains: [mountain]),
            representativePhotoSelector: PassThroughRepresentativePhotoSelector()
        )

        await initialModel.updateAlbum()

        let storedRecords = try container.mainContext.fetch(FetchDescriptor<StoredHikeRecord>())
        XCTAssertEqual(storedRecords.count, 1)
        XCTAssertEqual(initialModel.records.count, 1)
        XCTAssertEqual(initialModel.records.first?.photoLocalIdentifiers, photos.map(\.id))
        XCTAssertTrue(try initialModel.loadTrashedRecords().isEmpty)
        XCTAssertEqual(initialModel.autoArchivedCandidateCount, 0)
        XCTAssertEqual(initialModel.analysisSummary?.generatedRecordCount, 1)
    }

    func testExpansionScaffoldDerivesProgressFromAlbumRecords() async throws {
        let mountains = MountainStore.fallbackMountains
        let records = [
            HikeRecord(
                id: UUID(),
                mountain: mountains[0],
                startDate: .now,
                endDate: .now,
                photoLocalIdentifiers: ["one", "two"],
                coverPhotoID: "one",
                characterAssetName: mountains[0].characterAssetName
            ),
            HikeRecord(
                id: UUID(),
                mountain: mountains[2],
                startDate: .now,
                endDate: .now,
                photoLocalIdentifiers: ["three"],
                coverPhotoID: "three",
                characterAssetName: mountains[2].characterAssetName
            )
        ]
        let snapshot = await StaticSantagoExpansionService(mountains: mountains)
            .snapshot(for: records)

        XCTAssertEqual(snapshot.guides.count, 3)
        XCTAssertEqual(snapshot.challengeSummary.blackYakProgress.completedCount, 2)
        XCTAssertEqual(snapshot.challengeSummary.blackYakProgress.totalCount, 3)
        XCTAssertEqual(snapshot.challengeSummary.nationalParkProgress.completedCount, 2)
        XCTAssertEqual(snapshot.challengeSummary.stampProgress.completedCount, 2)
        XCTAssertEqual(snapshot.nationalParkCodex.filter(\.isUnlocked).count, 2)
        XCTAssertEqual(snapshot.characterCollection.filter(\.isCollected).count, 2)
        XCTAssertNotNil(snapshot.guide(for: mountains[0]))
    }

    func testMountainProfileUsesMountainStoryDescription() async throws {
        let mountain = MountainStore.fallbackMountains[0]
        let snapshot = await StaticSantagoExpansionService(mountains: [mountain])
            .snapshot(for: [])
        let guide = try XCTUnwrap(snapshot.guide(for: mountain))

        XCTAssertTrue(guide.profile.summary.contains(mountain.name))
        XCTAssertTrue(guide.profile.summary.contains(mountain.certificationPeakName ?? ""))
        XCTAssertFalse(guide.profile.summary.contains("사진을"))
        XCTAssertFalse(guide.profile.summary.contains("정리해요"))
        XCTAssertFalse(guide.profile.sourceDescription.isEmpty)
        XCTAssertFalse(guide.profile.sourceDescription.contains("웹 공개 자료"))
    }

    private static func makeTestImage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24))
        return renderer.image { context in
            UIColor.systemGreen.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 24, height: 24))
        }
    }

    private static func makeAutoReadyPhotos(
        mountain: Mountain,
        startDate: Date = Date(timeIntervalSince1970: 1_700_000_000),
        prefix: String = "auto-ready",
        count: Int = 12,
        durationMinutes: Int = 240,
        identifiers: [String] = []
    ) -> [PhotoMetadata] {
        let lastIndex = max(1, count - 1)

        return (0..<count).map { index in
            let progress = Double(index) / Double(lastIndex)
            let id = index < identifiers.count ? identifiers[index] : "\(prefix)-\(index + 1)"
            let latitude = mountain.latitude - 0.018 + 0.036 * progress
            let longitude = mountain.longitude - 0.005 + 0.010 * progress

            return PhotoMetadata(
                id: id,
                creationDate: startDate.addingTimeInterval(
                    TimeInterval(durationMinutes * 60) * progress
                ),
                coordinate: Coordinate(latitude: latitude, longitude: longitude)
            )
        }
    }

    private static func makeNeedsReviewPhotos(
        mountain: Mountain,
        startDate: Date = Date(timeIntervalSince1970: 1_700_000_000),
        count: Int = 8,
        durationMinutes: Int = 90
    ) -> [PhotoMetadata] {
        let lastIndex = max(1, count - 1)

        return (0..<count).map { index in
            let progress = Double(index) / Double(lastIndex)
            let latitude = mountain.latitude - 0.004 + 0.008 * progress
            let longitude = mountain.longitude - 0.001 + 0.002 * progress

            return PhotoMetadata(
                id: "needs-review-\(index + 1)",
                creationDate: startDate.addingTimeInterval(
                    TimeInterval(durationMinutes * 60) * progress
                ),
                coordinate: Coordinate(latitude: latitude, longitude: longitude)
            )
        }
    }

    #if targetEnvironment(simulator)
    func testSimulatorPhotoLibraryProvidesLaunchReadyMockAlbum() async throws {
        let mountains = MountainStore.fallbackMountains
        let photoService = SimulatorPhotoLibraryService(mountains: mountains)
        let photos = await photoService.fetchPhotoMetadata()
        let result = HikeGroupingService(
            matcher: MountainMatchingService(mountains: mountains)
        ).group(photos)

        XCTAssertEqual(photos.count, 25)
        XCTAssertEqual(result.matchedPhotoCount, 22)
        XCTAssertEqual(result.photosWithoutLocationCount, 1)
        XCTAssertEqual(result.photosWithoutDateCount, 1)
        XCTAssertEqual(result.records.count, 4)
        XCTAssertEqual(Set(result.records.map(\.mountain.id)), ["palgongsan", "gayasan", "seoraksan"])

        let image = await photoService.requestImage(
            for: "sim-palgongsan-feb-01",
            targetSize: CGSize(width: 180, height: 120)
        )
        XCTAssertNotNil(image)
    }
    #endif
}

@MainActor
private extension AppViewModel {
    convenience init(
        modelContext: ModelContext,
        photoService: PhotoLibraryServicing,
        albumExporter: PhotoAlbumExporting? = nil,
        groupingService: HikeGroupingService,
        expansionService: SantagoExpansionServicing? = nil,
        representativePhotoSelector: RepresentativePhotoSelecting? = nil,
        imageCache: AlbumImageCaching? = nil,
        backgroundExecution: BackgroundExecutionManaging? = nil,
        completionNotifier: AlbumCompletionNotifying? = nil
    ) {
        self.init(
            recordRepository: SwiftDataHikeRecordRepository(modelContext: modelContext),
            photoService: photoService,
            albumExporter: albumExporter,
            groupingService: groupingService,
            expansionService: expansionService
                ?? StaticSantagoExpansionService(mountains: MountainStore.fallbackMountains),
            representativePhotoSelector: representativePhotoSelector,
            imageCache: imageCache,
            backgroundExecution: backgroundExecution,
            completionNotifier: completionNotifier
        )
    }
}

private final class FakePhotoLibraryService: PhotoLibraryServicing {
    var photos: [PhotoMetadata]
    var image: UIImage?
    private(set) var requestedImageIDs: [String] = []
    private(set) var fetchCount = 0

    init(photos: [PhotoMetadata], image: UIImage? = nil) {
        self.photos = photos
        self.image = image
    }

    func currentAuthorizationStatus() -> PhotoAccessStatus { .authorized }
    func requestAuthorization() async -> PhotoAccessStatus { .authorized }
    func fetchPhotoMetadata() async -> [PhotoMetadata] {
        fetchCount += 1
        return photos
    }
    func fetchPhotoMetadata(for localIdentifiers: [String]) async -> [PhotoMetadata] {
        let metadataByID = Dictionary(uniqueKeysWithValues: photos.map { ($0.id, $0) })
        return localIdentifiers.compactMap { metadataByID[$0] }
    }
    func requestImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        requestedImageIDs.append(localIdentifier)
        return image
    }

    func requestAspectFitImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        requestedImageIDs.append(localIdentifier)
        return image
    }
}

private final class MeasuringPhotoLibraryService: PhotoLibraryServicing {
    private let image: UIImage
    private var activeRequestCount = 0
    private(set) var maximumConcurrentRequestCount = 0

    init(image: UIImage) {
        self.image = image
    }

    func currentAuthorizationStatus() -> PhotoAccessStatus { .authorized }
    func requestAuthorization() async -> PhotoAccessStatus { .authorized }
    func fetchPhotoMetadata() async -> [PhotoMetadata] { [] }
    func fetchPhotoMetadata(for localIdentifiers: [String]) async -> [PhotoMetadata] { [] }

    func requestImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        activeRequestCount += 1
        maximumConcurrentRequestCount = max(maximumConcurrentRequestCount, activeRequestCount)
        try? await Task.sleep(for: .milliseconds(40))
        activeRequestCount -= 1
        return image
    }

    func requestAspectFitImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        image
    }
}

private final class SlowPhotoLibraryService: PhotoLibraryServicing {
    private var didStartFetch = false
    private var fetchContinuation: CheckedContinuation<Void, Never>?

    func currentAuthorizationStatus() -> PhotoAccessStatus { .authorized }
    func requestAuthorization() async -> PhotoAccessStatus { .authorized }

    func waitForFetchStart() async {
        if didStartFetch {
            return
        }

        await withCheckedContinuation { continuation in
            fetchContinuation = continuation
        }
    }

    func fetchPhotoMetadata() async -> [PhotoMetadata] {
        didStartFetch = true
        fetchContinuation?.resume()
        fetchContinuation = nil
        try? await Task.sleep(for: .milliseconds(150))
        return []
    }

    func fetchPhotoMetadata(for localIdentifiers: [String]) async -> [PhotoMetadata] { [] }

    func requestImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? { nil }
    func requestAspectFitImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? { nil }
}

private final class BlockingAlbumImageCache: AlbumImageCaching {
    private var pendingIdentifiers: [String]
    private var didStart = false
    private var startContinuation: CheckedContinuation<Void, Never>?
    private var finishContinuation: CheckedContinuation<Void, Never>?
    private(set) var receivedIdentifiers: [String] = []

    init(pendingIdentifiers: [String] = []) {
        self.pendingIdentifiers = pendingIdentifiers
    }

    func cachedImage(for localIdentifier: String) -> UIImage? {
        nil
    }

    func pendingImageCacheIdentifiers() -> [String] {
        pendingIdentifiers
    }

    func cacheImages(
        for localIdentifiers: [String],
        targetSize: CGSize,
        progress: @escaping (AnalysisProgressCount) -> Void
    ) async -> AlbumImageCacheResult {
        receivedIdentifiers = localIdentifiers
        progress(AnalysisProgressCount(completedCount: 0, totalCount: localIdentifiers.count))
        didStart = true
        startContinuation?.resume()
        startContinuation = nil

        await withCheckedContinuation { continuation in
            finishContinuation = continuation
        }

        progress(AnalysisProgressCount(
            completedCount: localIdentifiers.count,
            totalCount: localIdentifiers.count
        ))
        pendingIdentifiers = []

        return AlbumImageCacheResult(
            localIdentifiers: localIdentifiers,
            completedCount: localIdentifiers.count,
            totalCount: localIdentifiers.count,
            pendingIdentifiers: []
        )
    }

    func removeImages(excluding localIdentifiers: Set<String>) {}

    func waitForStart() async {
        if didStart {
            return
        }

        await withCheckedContinuation { continuation in
            startContinuation = continuation
        }
    }

    func finish() {
        finishContinuation?.resume()
        finishContinuation = nil
    }
}

private final class SpyBackgroundExecutionManager: BackgroundExecutionManaging {
    private(set) var startedTaskNames: [String] = []
    private(set) var endedTaskCount = 0

    func beginTask(
        named name: String,
        onExpiration: @escaping () -> Void
    ) -> BackgroundExecutionToken {
        startedTaskNames.append(name)
        return BackgroundExecutionToken { [weak self] in
            self?.endedTaskCount += 1
        }
    }
}

private struct AlbumCompletionNotification: Equatable {
    let albumCount: Int
    let photoCount: Int
}

private final class SpyAlbumCompletionNotifier: AlbumCompletionNotifying {
    private(set) var prepareCount = 0
    private(set) var notifications: [AlbumCompletionNotification] = []

    func prepareForAlbumPreparationCompletionNotification() async -> Bool {
        prepareCount += 1
        return true
    }

    func notifyAlbumPreparationCompleted(albumCount: Int, photoCount: Int) async {
        notifications.append(AlbumCompletionNotification(
            albumCount: albumCount,
            photoCount: photoCount
        ))
    }
}

private struct PassThroughRepresentativePhotoSelector: RepresentativePhotoSelecting {
    func refineCoverPhotos(for records: [HikeRecord]) async -> [HikeRecord] {
        records
    }
}

private struct DroppingSinglePhotoRepresentativeSelector: RepresentativePhotoSelecting {
    func refineCoverPhotos(for records: [HikeRecord]) async -> [HikeRecord] {
        records.filter { $0.photoCount > 1 }
    }
}

private struct DroppingAllRepresentativeSelector: RepresentativePhotoSelecting {
    func refineCoverPhotos(for records: [HikeRecord]) async -> [HikeRecord] {
        []
    }
}
