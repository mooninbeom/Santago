import XCTest
@testable import Santago

@MainActor
final class PresentationViewModelTests: XCTestCase {
    func testAlbumDashboardViewModelBuildsStatsAndCollections() {
        let model = HikeLibraryModel.preview(state: .ready)
        let viewModel = AlbumDashboardViewModel(appViewModel: model)

        XCTAssertEqual(viewModel.records.count, model.records.count)
        XCTAssertEqual(viewModel.totalPhotos, model.records.reduce(0) { $0 + $1.photoCount })
        XCTAssertEqual(viewModel.mountainCount, Set(model.records.map(\.mountain.albumGroupingID)).count)
        XCTAssertEqual(viewModel.mountainCollections.count, viewModel.mountainCount)
        XCTAssertNotNil(viewModel.record(for: model.records[0].id))
        XCTAssertNotNil(viewModel.mountainCollection(for: model.records[0].mountain.albumGroupingID))
    }

    func testHikeRecordDetailViewModelOwnsPhotoViewerAndExportIntentState() {
        let model = HikeLibraryModel.preview(state: .ready)
        let record = model.records[0]
        let viewModel = HikeRecordDetailViewModel(appViewModel: model, record: record)

        viewModel.selectPhoto(localIdentifier: record.photoLocalIdentifiers[1])
        XCTAssertEqual(viewModel.selectedPhoto?.localIdentifier, record.photoLocalIdentifiers[1])

        viewModel.dismissPhotoViewer()
        XCTAssertNil(viewModel.selectedPhoto)

        viewModel.requestAlbumExport()
        XCTAssertTrue(viewModel.isShowingExportConfirmation)
    }

    func testMountainInfoHomeViewModelFiltersGuidesBySearchText() {
        let model = HikeLibraryModel.preview(state: .ready)
        let viewModel = MountainInfoHomeViewModel(appViewModel: model)

        viewModel.searchText = "설악"

        XCTAssertTrue(viewModel.isSearching)
        XCTAssertFalse(viewModel.filteredGuides.isEmpty)
        XCTAssertTrue(viewModel.filteredGuides.allSatisfy { guide in
            guide.mountain.name.contains("설악")
                || (guide.mountain.regionName?.contains("설악") ?? false)
        })
    }

    func testMountainInfoHomeViewModelStoresRecentSearchGuides() {
        let model = HikeLibraryModel.preview(state: .ready)
        let repository = InMemoryMountainSearchHistoryRepository()
        let viewModel = MountainInfoHomeViewModel(
            appViewModel: model,
            searchHistoryRepository: repository
        )
        let firstGuide = viewModel.guides[0]
        let secondGuide = viewModel.guides[1]

        viewModel.beginSearch()
        viewModel.selectGuide(firstGuide)
        viewModel.selectGuide(secondGuide)
        viewModel.selectGuide(firstGuide)

        XCTAssertTrue(viewModel.isSearchActive)
        XCTAssertEqual(repository.guideIDs, [firstGuide.id, secondGuide.id])
        XCTAssertEqual(viewModel.recentSearchGuides.map(\.id), [firstGuide.id, secondGuide.id])

        viewModel.removeRecentSearch(firstGuide)

        XCTAssertEqual(repository.guideIDs, [secondGuide.id])
        XCTAssertEqual(viewModel.recentSearchGuides.map(\.id), [secondGuide.id])
    }

    func testHikeCandidateScorerCanAutoGenerateStrongUrbanHike() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "geumjeongsan" })
        let photos = makeCandidatePhotos(
            mountain: mountain,
            count: 12,
            startOffset: (-0.018, -0.005),
            endOffset: (0.018, 0.005)
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 240)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .autoReady)
        XCTAssertGreaterThanOrEqual(item.score, 78)
    }

    func testHikeCandidateScorerTreatsGajisanAsNonUrbanAutoReadyCandidate() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "gajisan" })
        let photos = makeCandidatePhotos(
            mountain: mountain,
            count: 16,
            startOffset: (0.012, -0.006),
            endOffset: (0.012, 0.006)
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 240)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertFalse(item.isUrbanSensitive)
        XCTAssertEqual(item.decision, .autoReady)
    }

    func testHikeCandidateScorerAutoGeneratesStrongPeakHikeWithPhotoClusters() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "palgongsan" })
        let trailhead: (latitude: Double, longitude: Double) = (-0.060, -0.025)
        let peak: (latitude: Double, longitude: Double) = (0.0002, -0.0001)
        let returnPoint: (latitude: Double, longitude: Double) = (-0.059, -0.024)
        let trailheadOffsets = makeClusterOffsets(center: trailhead, count: 24)
        let peakOffsets = makeClusterOffsets(center: peak, count: 44, latitudeStep: 0.00003, longitudeStep: -0.00003)
        let returnOffsets = makeClusterOffsets(center: returnPoint, count: 24)
        let offsets = trailheadOffsets + peakOffsets + returnOffsets
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 240)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertTrue(item.isUrbanSensitive)
        XCTAssertEqual(item.decision, .autoReady)
    }

    func testHikeCandidateScorerAutoGeneratesTwoHourUrbanPeakHikeWithManyPhotos() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "biseulsan" })
        let trailhead: (latitude: Double, longitude: Double) = (-0.055, -0.010)
        let peak: (latitude: Double, longitude: Double) = (0.0002, -0.0001)
        let returnPoint: (latitude: Double, longitude: Double) = (-0.054, -0.009)
        let offsets = makeClusterOffsets(center: trailhead, count: 18)
            + makeClusterOffsets(center: peak, count: 22, latitudeStep: 0.00003, longitudeStep: -0.00003)
            + makeClusterOffsets(center: returnPoint, count: 18)
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 146)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertTrue(item.isUrbanSensitive)
        XCTAssertEqual(item.decision, .autoReady)
    }

    func testHikeCandidateScorerDemotesStationaryUrbanPhotos() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "geumjeongsan" })
        let photos = makeCandidatePhotos(
            mountain: mountain,
            count: 20,
            startOffset: (0.035, 0.0),
            endOffset: (0.0352, 0.0)
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 480)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .lowConfidence)
    }

    func testHikeCandidateScorerDoesNotAutoGenerateShortStopByPhotos() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })
        let photos = makeCandidatePhotos(
            mountain: mountain,
            count: 6,
            startOffset: (0.001, 0.001),
            endOffset: (0.0015, 0.0015)
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 10)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertNotEqual(item.decision, .autoReady)
    }

    func testHikeCandidateScorerKeepsShortModerateMovementInReview() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })
        let photos = makeCandidatePhotos(
            mountain: mountain,
            count: 8,
            startOffset: (-0.004, -0.001),
            endOffset: (0.004, 0.001)
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 90)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .needsReview)
    }

    func testHikeCandidateScorerKeepsFastTransitInReview() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })
        let photos = makeCandidatePhotos(
            mountain: mountain,
            count: 14,
            startOffset: (-0.055, -0.006),
            endOffset: (0.055, 0.006)
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 95)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .needsReview)
    }

    func testHikeCandidateScorerKeepsSummitTourismInReview() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })
        let photos = makeCandidatePhotos(
            mountain: mountain,
            count: 18,
            startOffset: (0.001, 0.0),
            endOffset: (0.006, 0.001)
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 150)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .needsReview)
    }

    func testHikeCandidateScorerTreatsMetropolitanMountainsAsUrbanSensitive() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "manisan" })
        let photos = makeCandidatePhotos(
            mountain: mountain,
            count: 14,
            startOffset: (0.030, 0.0),
            endOffset: (0.037, 0.002)
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 240)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertTrue(item.isUrbanSensitive)
        XCTAssertEqual(item.decision, .needsReview)
    }

    func testHikeCandidateScorerIgnoresSingleGPSOutlierForMovement() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })
        let clusteredOffsets = (0..<17).map { index in
            let jitter = Double(index % 4) * 0.00008
            return (latitude: 0.001 + jitter, longitude: jitter)
        }
        let photos = makeCandidatePhotos(
            mountain: mountain,
            offsets: clusteredOffsets + [(latitude: 0.055, longitude: 0.0)]
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 240)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertLessThan(item.movementMeters, 900)
        XCTAssertEqual(item.decision, .needsReview)
    }

    func testHikeCandidateScorerKeepsTwoLocationClustersInReview() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })
        let firstCluster = (0..<9).map { index in
            let jitter = Double(index % 4) * 0.00008
            return (latitude: 0.001 + jitter, longitude: jitter)
        }
        let secondCluster = (9..<18).map { index in
            let jitter = Double(index % 4) * 0.00008
            return (latitude: 0.030 + jitter, longitude: 0.004 + jitter)
        }
        let photos = makeCandidatePhotos(
            mountain: mountain,
            offsets: firstCluster + secondCluster
        )
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 240)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .needsReview)
    }

    func testHikeCandidateScorerAutoGeneratesOutAndBackHike() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "geumjeongsan" })
        let lastIndex = 19
        let offsets = (0...lastIndex).map { index in
            let progress = Double(index) / Double(lastIndex)
            let legProgress = progress <= 0.5 ? progress * 2 : (1 - progress) * 2

            return (
                latitude: -0.014 + 0.028 * legProgress,
                longitude: -0.004 + 0.008 * legProgress
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 260)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .autoReady)
    }

    func testHikeCandidateScorerAutoGeneratesCompactLoopHike() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "geumjeongsan" })
        let photoCount = 22
        let offsets = (0..<photoCount).map { index in
            let angle = Double(index) / Double(photoCount - 1) * 2 * Double.pi
            return (
                latitude: 0.0032 * sin(angle),
                longitude: 0.0040 * cos(angle)
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 220)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .autoReady)
        XCTAssertGreaterThan(item.movementMeters, 1_600)
    }

    func testHikeCandidateScorerAutoGeneratesBundledOfficialCourse() throws {
        let mountains = MountainStore.load()
        let course = try XCTUnwrap(MountainCourseStore.load().first { $0.id == "gwanaksan-official-summit-route" })
        let mountain = try XCTUnwrap(mountains.first { $0.id == course.mountainId })
        let routePoints = sampledCoordinates(course.routePoints, count: 24)
        let offsets = routePoints.map { coordinate in
            (
                latitude: coordinate.latitude - mountain.latitude,
                longitude: coordinate.longitude - mountain.longitude
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(
            mountain: mountain,
            photos: photos,
            durationMinutes: try XCTUnwrap(course.durationMinutes)
        )

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .autoReady)
    }

    func testHikeCandidateScorerSurfacesShortOfficialCourseSegmentForReview() throws {
        let mountains = MountainStore.load()
        let course = try XCTUnwrap(MountainCourseStore.load().first { $0.id == "gwanaksan-official-summit-route" })
        let mountain = try XCTUnwrap(mountains.first { $0.id == course.mountainId })
        let routeSegment = Array(course.routePoints.prefix(max(2, course.routePoints.count / 4)))
        let routePoints = sampledCoordinates(routeSegment, count: 8)
        let offsets = routePoints.map { coordinate in
            (
                latitude: coordinate.latitude - mountain.latitude,
                longitude: coordinate.longitude - mountain.longitude
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 45)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .needsReview)
    }

    func testHikeCandidateScorerDoesNotAutoGenerateStationarySummitVisit() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "geumjeongsan" })
        let offsets = (0..<20).map { index in
            let jitter = Double(index % 5) * 0.00006
            return (latitude: 0.001 + jitter, longitude: jitter)
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 180)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .lowConfidence)
    }

    func testHikeCandidateScorerAutoGeneratesNoisyHike() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "geumjeongsan" })
        let lastIndex = 17
        let offsets = (0...lastIndex).map { index in
            if index == lastIndex - 1 {
                return (latitude: 0.055, longitude: 0.0)
            }

            let progress = Double(index) / Double(lastIndex)
            let jitter = Double((index % 3) - 1) * 0.00012

            return (
                latitude: -0.014 + 0.028 * progress + jitter,
                longitude: -0.004 + 0.008 * progress - jitter
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 240)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .autoReady)
    }

    func testHikeCandidateScorerIgnoresMultipleGPSOutliersForHike() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "geumjeongsan" })
        let lastIndex = 23
        let outlierIndexes: [Int: (latitude: Double, longitude: Double)] = [
            19: (latitude: 0.055, longitude: 0.0),
            21: (latitude: -0.050, longitude: 0.046),
            22: (latitude: 0.048, longitude: -0.050)
        ]
        let offsets = (0...lastIndex).map { index in
            if let outlier = outlierIndexes[index] {
                return outlier
            }

            let progress = Double(index) / Double(lastIndex)
            let jitter = Double((index % 3) - 1) * 0.00012

            return (
                latitude: -0.014 + 0.028 * progress + jitter,
                longitude: -0.004 + 0.008 * progress - jitter
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 260)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .autoReady)
    }

    func testHikeCandidateScorerDemotesStationaryPhotosWithMultipleGPSOutliers() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "geumjeongsan" })
        let outlierIndexes: [Int: (latitude: Double, longitude: Double)] = [
            18: (latitude: 0.055, longitude: 0.0),
            20: (latitude: -0.050, longitude: 0.046),
            22: (latitude: 0.048, longitude: -0.050)
        ]
        let offsets = (0..<24).map { index in
            if let outlier = outlierIndexes[index] {
                return outlier
            }

            let jitter = Double(index % 5) * 0.00006
            return (latitude: 0.001 + jitter, longitude: jitter)
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 260)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .lowConfidence)
    }

    func testHikeCandidateScorerDemotesStationaryPhotosWithGPSDrift() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "geumjeongsan" })
        let latitudeJitters = [-0.00055, 0.00050, -0.00045, 0.00055, -0.00050, 0.00045]
        let longitudeJitters = [0.00045, -0.00055, 0.00050, -0.00045, 0.00055, -0.00050]
        let offsets = (0..<28).map { index in
            let phase = index % latitudeJitters.count
            return (
                latitude: 0.001 + latitudeJitters[phase],
                longitude: longitudeJitters[phase]
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 260)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .lowConfidence)
        XCTAssertLessThan(item.movementMeters, 550)
    }

    func testHikeCandidateScorerKeepsOuterRoadMovementInReview() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "hambaeksan" })
        let latitudeOffset = 0.065
        let lastIndex = 19
        let offsets = (0...lastIndex).map { index in
            let progress = Double(index) / Double(lastIndex)
            let roadCurve = Double((index % 5) - 2) * 0.00016

            return (
                latitude: latitudeOffset + roadCurve,
                longitude: -0.014 + 0.028 * progress
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 240)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .needsReview)
    }

    func testHikeCandidateScorerDoesNotAutoGenerateUrbanLifeLoop() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "gwanaksan" })
        let photoCount = 26
        let offsets = (0..<photoCount).map { index in
            let angle = Double(index) / Double(max(1, photoCount - 1)) * 2 * Double.pi
            let commuteWave = Double((index % 5) - 2) * 0.00018

            return (
                latitude: 0.017 + 0.0068 * sin(angle) + commuteWave,
                longitude: -0.010 + 0.0090 * cos(angle)
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 260)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertNotEqual(item.decision, .autoReady)
    }

    func testHikeCandidateScorerKeepsUrbanMixedLifeAndHikeInReview() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "gwanaksan" })
        let prefix = (0..<6).map { index in
            let angle = Double(index) / 5 * 2 * Double.pi
            return (
                latitude: 0.018 + 0.0012 * sin(angle),
                longitude: -0.012 + 0.0010 * cos(angle)
            )
        }
        let hike = (0..<18).map { index in
            let progress = Double(index) / 17
            let ridgeWave = sin(progress * Double.pi) * 0.0012
            return (
                latitude: -0.007 + 0.014 * progress,
                longitude: -0.003 + 0.006 * progress + ridgeWave
            )
        }
        let suffix = (0..<6).map { index in
            let angle = Double(index) / 5 * 2 * Double.pi
            return (
                latitude: 0.019 + 0.0010 * sin(angle),
                longitude: -0.011 + 0.0011 * cos(angle)
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: prefix + hike + suffix)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 340)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .needsReview)
    }

    func testHikeCandidateScorerKeepsMountainRoadDriveInReview() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "hambaeksan" })
        let photoCount = 24
        let offsets = (0..<photoCount).map { index in
            let progress = Double(index) / Double(max(1, photoCount - 1))
            let roadCurve = sin(progress * 4 * Double.pi) * 0.0012

            return (
                latitude: 0.030 - 0.029 * progress,
                longitude: -0.002 + 0.002 * progress + roadCurve
            )
        }
        let photos = makeCandidatePhotos(mountain: mountain, offsets: offsets)
        let record = makeCandidateRecord(mountain: mountain, photos: photos, durationMinutes: 85)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: [record], photos: photos).first)

        XCTAssertEqual(item.decision, .needsReview)
    }
}

private func makeCandidateRecord(
    mountain: Mountain,
    photos: [PhotoMetadata],
    durationMinutes: Int
) -> HikeRecord {
    let startDate = Date(timeIntervalSince1970: 1_800_000_000)
    return HikeRecord(
        id: UUID(),
        mountain: mountain,
        startDate: startDate,
        endDate: startDate.addingTimeInterval(TimeInterval(durationMinutes * 60)),
        photoLocalIdentifiers: photos.map(\.id),
        coverPhotoID: photos.first?.id ?? "",
        characterAssetName: nil
    )
}

private func makeCandidatePhotos(
    mountain: Mountain,
    count: Int,
    startOffset: (latitude: Double, longitude: Double),
    endOffset: (latitude: Double, longitude: Double)
) -> [PhotoMetadata] {
    let startDate = Date(timeIntervalSince1970: 1_800_000_000)
    let lastIndex = max(1, count - 1)

    return (0..<count).map { index in
        let progress = Double(index) / Double(lastIndex)
        let latitude = mountain.latitude + startOffset.latitude
            + (endOffset.latitude - startOffset.latitude) * progress
        let longitude = mountain.longitude + startOffset.longitude
            + (endOffset.longitude - startOffset.longitude) * progress

        return PhotoMetadata(
            id: "candidate-\(mountain.id)-\(index)",
            creationDate: startDate.addingTimeInterval(TimeInterval(index * 60)),
            coordinate: Coordinate(latitude: latitude, longitude: longitude)
        )
    }
}

private func makeClusterOffsets(
    center: (latitude: Double, longitude: Double),
    count: Int,
    latitudeStep: Double = 0.00004,
    longitudeStep: Double = 0.00004
) -> [(latitude: Double, longitude: Double)] {
    (0..<count).map { index in
        (
            latitude: center.latitude + Double(index % 4) * latitudeStep,
            longitude: center.longitude + Double(index % 3) * longitudeStep
        )
    }
}

private func makeCandidatePhotos(
    mountain: Mountain,
    offsets: [(latitude: Double, longitude: Double)]
) -> [PhotoMetadata] {
    let startDate = Date(timeIntervalSince1970: 1_800_000_000)

    return offsets.enumerated().map { index, offset in
        PhotoMetadata(
            id: "candidate-\(mountain.id)-custom-\(index)",
            creationDate: startDate.addingTimeInterval(TimeInterval(index * 60)),
            coordinate: Coordinate(
                latitude: mountain.latitude + offset.latitude,
                longitude: mountain.longitude + offset.longitude
            )
        )
    }
}

private func sampledCoordinates(_ coordinates: [Coordinate], count: Int) -> [Coordinate] {
    guard count > 1, coordinates.count > count else {
        return coordinates
    }

    let lastSourceIndex = coordinates.count - 1
    let lastSampleIndex = count - 1

    return (0..<count).map { index in
        let sourceIndex = Int((Double(index) / Double(lastSampleIndex) * Double(lastSourceIndex)).rounded())
        return coordinates[min(sourceIndex, lastSourceIndex)]
    }
}

private final class InMemoryMountainSearchHistoryRepository: MountainSearchHistoryRepository {
    var guideIDs: [String]

    init(guideIDs: [String] = []) {
        self.guideIDs = guideIDs
    }

    func loadRecentGuideIDs() -> [String] {
        guideIDs
    }

    func saveRecentGuideIDs(_ guideIDs: [String]) {
        self.guideIDs = guideIDs
    }
}
