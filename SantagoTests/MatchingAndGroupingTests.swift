import XCTest
import UIKit
@testable import Santago

final class MatchingAndGroupingTests: XCTestCase {
    func testBundledMountainCatalogContainsBlackYakOneHundred() {
        let mountains = MountainStore.load()
        let blackYakMountains = mountains.filter(\.isBlackYak100)

        XCTAssertGreaterThanOrEqual(mountains.count, 100)
        XCTAssertEqual(Set(mountains.map(\.id)).count, mountains.count)
        XCTAssertEqual(blackYakMountains.count, 100)
        XCTAssertEqual(blackYakMountains.first?.blackYak100Order, 1)
        XCTAssertEqual(blackYakMountains.last?.blackYak100Order, 100)
        XCTAssertTrue(mountains.allSatisfy { (33...39).contains($0.latitude) })
        XCTAssertTrue(mountains.allSatisfy { (124...132).contains($0.longitude) })
        XCTAssertTrue(mountains.allSatisfy { ($0.elevationMeters ?? 0) > 0 })
        XCTAssertTrue(mountains.allSatisfy { $0.matchingRadiusMeters > 0 })
        XCTAssertTrue(mountains.contains { $0.id == "palgongsan" })
        XCTAssertTrue(mountains.contains { $0.id == "gayasan" })
        XCTAssertTrue(mountains.contains { $0.id == "seoraksan" })
        XCTAssertTrue(mountains.contains { $0.id == "apsan" && !$0.isBlackYak100 })
        XCTAssertTrue(mountains.contains { $0.id == "gwanggyosan" && !$0.isBlackYak100 })
        XCTAssertTrue(mountains.contains { $0.id == "bulamsan" && !$0.isBlackYak100 })
        XCTAssertTrue(mountains.contains { $0.id == "inwangsan" && !$0.isBlackYak100 })
        XCTAssertTrue(mountains.contains { $0.id == "muhaksan" && !$0.isBlackYak100 })
        XCTAssertTrue(mountains.contains { $0.id == "tohamsan" && !$0.isBlackYak100 })
        XCTAssertTrue(mountains.contains { $0.id == "jangboksan" && !$0.isBlackYak100 })
        XCTAssertTrue(mountains.contains { $0.id == "sineosan" && !$0.isBlackYak100 })
        XCTAssertTrue(mountains.contains { $0.id == "unjesan" && !$0.isBlackYak100 })
    }

    func testBundledNationalParkBoundariesCoverNationalParkMountains() {
        let boundaries = NationalParkBoundaryStore.load()
        let boundaryNames = Set(boundaries.map(\.parkName))
        let nationalParkNames = Set(
            MountainStore.load()
                .compactMap(\.normalizedNationalParkName)
        )

        XCTAssertGreaterThanOrEqual(boundaries.count, 20)
        XCTAssertEqual(boundaryNames, nationalParkNames)
        XCTAssertTrue(boundaries.allSatisfy { !$0.rings.isEmpty })
        XCTAssertTrue(boundaries.allSatisfy {
            $0.sourceQuality == "officialNationalParkBoundary"
                || $0.sourceQuality == "naverHikingLayerUserGuidedEnvelopeUrbanAreaExcludedCandidate"
        })
    }

    func testBundledMountainBoundariesContainBiseulsanDullegilCandidate() throws {
        let boundaries = MountainBoundaryStore.load()
        let biseulsanBoundary = try XCTUnwrap(boundaries.first { $0.mountainId == "biseulsan" })
        let okyeonjiCutCoordinate = Coordinate(latitude: 35.755, longitude: 128.495)
        let apsanCutCoordinate = Coordinate(latitude: 35.825, longitude: 128.595)

        XCTAssertGreaterThanOrEqual(boundaries.count, 1)
        XCTAssertEqual(biseulsanBoundary.sourceQuality, "userProvidedDullegilTrackBoundaryUserAdjustedExclusionsCandidate")
        XCTAssertTrue((biseulsanBoundary.rings.first?.count ?? 0) > 1_000)
        XCTAssertFalse(biseulsanBoundary.contains(okyeonjiCutCoordinate))
        XCTAssertFalse(biseulsanBoundary.contains(apsanCutCoordinate))
    }

    func testApsanMountainBoundaryUsesStrictUrbanGuide() throws {
        let apsan = try XCTUnwrap(MountainStore.load().first { $0.id == "apsan" })
        let boundary = try XCTUnwrap(MountainBoundaryStore.load().first { $0.mountainId == "apsan" })
        let northDaemyeongUrbanCoordinate = Coordinate(latitude: 35.833, longitude: 128.585)
        let northNamguUrbanCoordinate = Coordinate(latitude: 35.832, longitude: 128.570)
        let eastPadoUrbanCoordinate = Coordinate(latitude: 35.817, longitude: 128.617)
        let westDalseoUrbanCoordinate = Coordinate(latitude: 35.823, longitude: 128.531)
        let southChoejeongsanCoordinate = Coordinate(latitude: 35.790, longitude: 128.590)
        let boundaryService = MountainMatchingService(mountains: [apsan])

        XCTAssertEqual(boundary.sourceQuality, "naverHikingLayerUserGuidedStrictUrbanBoundaryCandidate")
        XCTAssertTrue(boundary.contains(apsan.coordinate))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 35.821, longitude: 128.548)))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 35.806, longitude: 128.585)))
        XCTAssertFalse(boundary.contains(northDaemyeongUrbanCoordinate))
        XCTAssertFalse(boundary.contains(northNamguUrbanCoordinate))
        XCTAssertFalse(boundary.contains(eastPadoUrbanCoordinate))
        XCTAssertFalse(boundary.contains(westDalseoUrbanCoordinate))
        XCTAssertFalse(boundary.contains(southChoejeongsanCoordinate))
        XCTAssertEqual(boundaryService.nearestMatch(to: apsan.coordinate)?.mountain.id, "apsan")
        XCTAssertNil(boundaryService.nearestMatch(to: northDaemyeongUrbanCoordinate))
    }

    func testGwanggyosanMountainBoundaryUsesUserGuidedOneHundredPlusGuide() throws {
        let gwanggyosan = try XCTUnwrap(MountainStore.load().first { $0.id == "gwanggyosan" })
        let boundary = try XCTUnwrap(MountainBoundaryStore.load().first { $0.mountainId == "gwanggyosan" })
        let westAnyangUrbanCoordinate = Coordinate(latitude: 37.386, longitude: 126.940)
        let eastBundangUrbanCoordinate = Coordinate(latitude: 37.360, longitude: 127.100)
        let southSuwonUrbanCoordinate = Coordinate(latitude: 37.280, longitude: 127.020)
        let boundaryService = MountainMatchingService(mountains: [gwanggyosan])

        XCTAssertEqual(boundary.sourceQuality, "naverHikingLayerUserGuidedEnvelopeCandidate")
        XCTAssertTrue(boundary.contains(gwanggyosan.coordinate))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 37.357, longitude: 127.001)))
        XCTAssertFalse(boundary.contains(westAnyangUrbanCoordinate))
        XCTAssertFalse(boundary.contains(eastBundangUrbanCoordinate))
        XCTAssertFalse(boundary.contains(southSuwonUrbanCoordinate))
        XCTAssertEqual(boundaryService.nearestMatch(to: gwanggyosan.coordinate)?.mountain.id, "gwanggyosan")
        XCTAssertNil(boundaryService.nearestMatch(to: eastBundangUrbanCoordinate))
    }

    func testBulamsanMountainBoundaryUsesUserGuidedOneHundredPlusGuide() throws {
        let bulamsan = try XCTUnwrap(MountainStore.load().first { $0.id == "bulamsan" })
        let boundary = try XCTUnwrap(MountainBoundaryStore.load().first { $0.mountainId == "bulamsan" })
        let westSanggyeUrbanCoordinate = Coordinate(latitude: 37.662, longitude: 127.074)
        let eastByeollaeUrbanCoordinate = Coordinate(latitude: 37.666, longitude: 127.126)
        let northSuraksanCoordinate = Coordinate(latitude: 37.699, longitude: 127.081)
        let boundaryService = MountainMatchingService(mountains: [bulamsan])

        XCTAssertEqual(boundary.sourceQuality, "naverHikingLayerUserGuidedEnvelopeCandidate")
        XCTAssertTrue(boundary.contains(bulamsan.coordinate))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 37.65483, longitude: 127.089848)))
        XCTAssertFalse(boundary.contains(westSanggyeUrbanCoordinate))
        XCTAssertFalse(boundary.contains(eastByeollaeUrbanCoordinate))
        XCTAssertFalse(boundary.contains(northSuraksanCoordinate))
        XCTAssertEqual(boundaryService.nearestMatch(to: bulamsan.coordinate)?.mountain.id, "bulamsan")
        XCTAssertNil(boundaryService.nearestMatch(to: northSuraksanCoordinate))
    }

    func testInwangsanMountainBoundaryUsesUserGuidedUrbanOneHundredPlusGuide() throws {
        let inwangsan = try XCTUnwrap(MountainStore.load().first { $0.id == "inwangsan" })
        let boundary = try XCTUnwrap(MountainBoundaryStore.load().first { $0.mountainId == "inwangsan" })
        let westHongjeUrbanCoordinate = Coordinate(latitude: 37.586, longitude: 126.944)
        let eastGyeongbokgungUrbanCoordinate = Coordinate(latitude: 37.581, longitude: 126.976)
        let northBugaksanCoordinate = Coordinate(latitude: 37.602, longitude: 126.965)
        let boundaryService = MountainMatchingService(mountains: [inwangsan])

        XCTAssertEqual(boundary.sourceQuality, "naverHikingLayerUserGuidedUrbanBoundaryCandidate")
        XCTAssertTrue(boundary.contains(inwangsan.coordinate))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 37.5775, longitude: 126.9575)))
        XCTAssertFalse(boundary.contains(westHongjeUrbanCoordinate))
        XCTAssertFalse(boundary.contains(eastGyeongbokgungUrbanCoordinate))
        XCTAssertFalse(boundary.contains(northBugaksanCoordinate))
        XCTAssertEqual(boundaryService.nearestMatch(to: inwangsan.coordinate)?.mountain.id, "inwangsan")
        XCTAssertNil(boundaryService.nearestMatch(to: eastGyeongbokgungUrbanCoordinate))
    }

    func testMuhaksanMountainBoundaryUsesUserGuidedMasanUrbanOneHundredPlusGuide() throws {
        let muhaksan = try XCTUnwrap(MountainStore.load().first { $0.id == "muhaksan" })
        let boundary = try XCTUnwrap(MountainBoundaryStore.load().first { $0.mountainId == "muhaksan" })
        let eastMasanUrbanCoordinate = Coordinate(latitude: 35.213, longitude: 128.585)
        let masanBayCoordinate = Coordinate(latitude: 35.190, longitude: 128.585)
        let westGwangryeosanCoordinate = Coordinate(latitude: 35.210, longitude: 128.492)
        let boundaryService = MountainMatchingService(mountains: [muhaksan])

        XCTAssertEqual(boundary.sourceQuality, "naverHikingLayerUserGuidedMasanUrbanBoundaryCandidate")
        XCTAssertTrue(boundary.contains(muhaksan.coordinate))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 35.181, longitude: 128.535)))
        XCTAssertFalse(boundary.contains(eastMasanUrbanCoordinate))
        XCTAssertFalse(boundary.contains(masanBayCoordinate))
        XCTAssertFalse(boundary.contains(westGwangryeosanCoordinate))
        XCTAssertEqual(boundaryService.nearestMatch(to: muhaksan.coordinate)?.mountain.id, "muhaksan")
        XCTAssertNil(boundaryService.nearestMatch(to: eastMasanUrbanCoordinate))
    }

    func testTohamsanNationalParkOverlayUsesGyeongjuNationalParkBoundary() throws {
        let tohamsan = try XCTUnwrap(MountainStore.load().first { $0.id == "tohamsan" })
        let boundary = try XCTUnwrap(MountainBoundaryStore.load().first { $0.mountainId == "tohamsan" })
        let nationalParkBoundary = try XCTUnwrap(NationalParkBoundaryStore.load().first { $0.parkName == tohamsan.nationalParkName })
        let bomunLakeCoordinate = Coordinate(latitude: 35.835, longitude: 129.292)
        let eastDonghaeExpresswayCoordinate = Coordinate(latitude: 35.802, longitude: 129.395)
        let southHamwolsanCoordinate = Coordinate(latitude: 35.742, longitude: 129.340)
        let overlay = AlbumMapBoundaryOverlay.resolve(for: tohamsan)

        XCTAssertEqual(boundary.sourceQuality, "naverHikingLayerUserGuidedGyeongjuNationalParkBoundaryCandidate")
        XCTAssertTrue(boundary.contains(tohamsan.coordinate))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 35.790, longitude: 129.332)))
        XCTAssertFalse(boundary.contains(bomunLakeCoordinate))
        XCTAssertFalse(boundary.contains(eastDonghaeExpresswayCoordinate))
        XCTAssertFalse(boundary.contains(southHamwolsanCoordinate))
        XCTAssertEqual(overlay.sourceKind, .nationalParkBoundary)
        XCTAssertEqual(overlay.displayName, nationalParkBoundary.parkName)
        XCTAssertEqual(overlay.coordinatesForFit.count, nationalParkBoundary.rings.flatMap { $0 }.count)
    }

    func testJangboksanMountainBoundaryUsesUserGuidedJinhaeUrbanOneHundredPlusGuide() throws {
        let jangboksan = try XCTUnwrap(MountainStore.load().first { $0.id == "jangboksan" })
        let boundary = try XCTUnwrap(MountainBoundaryStore.load().first { $0.mountainId == "jangboksan" })
        let northIndustrialCoordinate = Coordinate(latitude: 35.205, longitude: 128.665)
        let southTaebaekUrbanCoordinate = Coordinate(latitude: 35.141, longitude: 128.675)
        let westSanseongsanCoordinate = Coordinate(latitude: 35.151, longitude: 128.626)
        let eastUngsanCoordinate = Coordinate(latitude: 35.190, longitude: 128.735)
        let boundaryService = MountainMatchingService(mountains: [jangboksan])

        XCTAssertEqual(boundary.sourceQuality, "naverHikingLayerUserGuidedJinhaeUrbanBoundaryCandidate")
        XCTAssertTrue(boundary.contains(jangboksan.coordinate))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 35.1595, longitude: 128.6685)))
        XCTAssertFalse(boundary.contains(northIndustrialCoordinate))
        XCTAssertFalse(boundary.contains(southTaebaekUrbanCoordinate))
        XCTAssertFalse(boundary.contains(westSanseongsanCoordinate))
        XCTAssertFalse(boundary.contains(eastUngsanCoordinate))
        XCTAssertEqual(boundaryService.nearestMatch(to: jangboksan.coordinate)?.mountain.id, "jangboksan")
        XCTAssertNil(boundaryService.nearestMatch(to: northIndustrialCoordinate))
    }

    func testSineosanMountainBoundaryUsesUserGuidedGimhaeUrbanOneHundredPlusGuide() throws {
        let sineosan = try XCTUnwrap(MountainStore.load().first { $0.id == "sineosan" })
        let boundary = try XCTUnwrap(MountainBoundaryStore.load().first { $0.mountainId == "sineosan" })
        let westGimhaeUrbanCoordinate = Coordinate(latitude: 35.235, longitude: 128.890)
        let northDongSineosanCoordinate = Coordinate(latitude: 35.318, longitude: 128.985)
        let eastDaedongICCoordinate = Coordinate(latitude: 35.273, longitude: 129.000)
        let southDaedongPlainCoordinate = Coordinate(latitude: 35.217, longitude: 128.973)
        let boundaryService = MountainMatchingService(mountains: [sineosan])

        XCTAssertEqual(boundary.sourceQuality, "naverHikingLayerUserGuidedGimhaeUrbanBoundaryCandidate")
        XCTAssertTrue(boundary.contains(sineosan.coordinate))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 35.298, longitude: 128.922)))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 35.259, longitude: 128.912)))
        XCTAssertFalse(boundary.contains(westGimhaeUrbanCoordinate))
        XCTAssertFalse(boundary.contains(northDongSineosanCoordinate))
        XCTAssertFalse(boundary.contains(eastDaedongICCoordinate))
        XCTAssertFalse(boundary.contains(southDaedongPlainCoordinate))
        XCTAssertEqual(boundaryService.nearestMatch(to: sineosan.coordinate)?.mountain.id, "sineosan")
        XCTAssertNil(boundaryService.nearestMatch(to: eastDaedongICCoordinate))
    }

    func testUnjesanMountainBoundaryUsesUserGuidedPohangUrbanOneHundredPlusGuide() throws {
        let unjesan = try XCTUnwrap(MountainStore.load().first { $0.id == "unjesan" })
        let boundary = try XCTUnwrap(MountainBoundaryStore.load().first { $0.mountainId == "unjesan" })
        let northIndustrialCoordinate = Coordinate(latitude: 35.972, longitude: 129.355)
        let eastOcheonUrbanCoordinate = Coordinate(latitude: 35.918, longitude: 129.405)
        let southHangsariOutsideCoordinate = Coordinate(latitude: 35.875, longitude: 129.360)
        let westHillsideCCCoordinate = Coordinate(latitude: 35.900, longitude: 129.285)
        let boundaryService = MountainMatchingService(mountains: [unjesan])

        XCTAssertEqual(boundary.sourceQuality, "naverHikingLayerUserGuidedPohangUrbanBoundaryCandidate")
        XCTAssertTrue(boundary.contains(unjesan.coordinate))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 35.902, longitude: 129.323)))
        XCTAssertTrue(boundary.contains(Coordinate(latitude: 35.915, longitude: 129.373)))
        XCTAssertFalse(boundary.contains(northIndustrialCoordinate))
        XCTAssertFalse(boundary.contains(eastOcheonUrbanCoordinate))
        XCTAssertFalse(boundary.contains(southHangsariOutsideCoordinate))
        XCTAssertFalse(boundary.contains(westHillsideCCCoordinate))
        XCTAssertEqual(boundaryService.nearestMatch(to: unjesan.coordinate)?.mountain.id, "unjesan")
        XCTAssertNil(boundaryService.nearestMatch(to: eastOcheonUrbanCoordinate))
    }

    func testNationalParkBoundaryStillMatchesPeakCoordinate() throws {
        let seoraksan = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })
        let service = MountainMatchingService(mountains: [seoraksan])

        let match = service.nearestMatch(to: seoraksan.coordinate)

        XCTAssertEqual(match?.mountain.id, "seoraksan")
    }

    func testNationalParkMountainsDoNotFallBackToLegacyRadiusWhenBoundaryIsMissing() throws {
        let seoraksan = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })
        let coordinateInsideLegacyRadius = Coordinate(latitude: 38.207, longitude: 128.591)
        let missingBoundaryService = MountainMatchingService(
            mountains: [seoraksan],
            nationalParkBoundaries: []
        )
        let boundaryService = MountainMatchingService(mountains: [seoraksan])

        XCTAssertNil(missingBoundaryService.nearestMatch(to: seoraksan.coordinate))
        XCTAssertNil(missingBoundaryService.nearestMatch(to: coordinateInsideLegacyRadius))
        XCTAssertNil(boundaryService.nearestMatch(to: coordinateInsideLegacyRadius))
    }

    func testBiseulsanMountainBoundaryRejectsLegacyRadiusOnlyFalsePositive() throws {
        let biseulsan = try XCTUnwrap(MountainStore.load().first { $0.id == "biseulsan" })
        let coordinateInsideLegacyRadiusOutsideBoundary = Coordinate(latitude: 35.72, longitude: 128.43)
        let radiusOnlyService = MountainMatchingService(
            mountains: [biseulsan],
            mountainBoundaries: []
        )
        let boundaryService = MountainMatchingService(mountains: [biseulsan])

        XCTAssertEqual(radiusOnlyService.nearestMatch(to: coordinateInsideLegacyRadiusOutsideBoundary)?.mountain.id, "biseulsan")
        XCTAssertNil(boundaryService.nearestMatch(to: coordinateInsideLegacyRadiusOutsideBoundary))
        XCTAssertEqual(boundaryService.nearestMatch(to: biseulsan.coordinate)?.mountain.id, "biseulsan")
    }

    func testKnownCourseCorridorRecoversTrailPhotosOutsideTightBoundary() throws {
        let cheonmasan = try XCTUnwrap(MountainStore.load().first { $0.id == "cheonmasan" })
        let course = try XCTUnwrap(MountainCourseStore.load().first { $0.id == "cheonmasan-official-summit-route" })
        let trailheadCoordinate = try XCTUnwrap(course.routePoints.first)
        let boundaryOnlyService = MountainMatchingService(
            mountains: [cheonmasan],
            mountainCourses: []
        )
        let courseAwareService = MountainMatchingService(mountains: [cheonmasan])

        XCTAssertNil(boundaryOnlyService.nearestMatch(to: trailheadCoordinate))
        XCTAssertEqual(courseAwareService.nearestMatch(to: trailheadCoordinate)?.mountain.id, "cheonmasan")
    }

    func testAlbumMapBoundaryResolverUsesMountainBoundaryFirst() throws {
        let biseulsan = try XCTUnwrap(MountainStore.load().first { $0.id == "biseulsan" })

        let overlay = AlbumMapBoundaryOverlay.resolve(for: biseulsan)

        XCTAssertEqual(overlay.sourceKind, .mountainBoundary)
        XCTAssertEqual(overlay.displayName, biseulsan.albumDisplayName)
        XCTAssertGreaterThan(overlay.coordinatesForFit.count, 1_000)
    }

    func testAlbumMapBoundaryResolverUsesNationalParkBoundaryForNationalParkMountain() throws {
        let seoraksan = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })

        let overlay = AlbumMapBoundaryOverlay.resolve(for: seoraksan)

        XCTAssertEqual(overlay.sourceKind, .nationalParkBoundary)
        XCTAssertEqual(overlay.displayName, seoraksan.nationalParkName)
        XCTAssertFalse(overlay.coordinatesForFit.isEmpty)
    }

    func testAlbumMapBoundaryResolverDoesNotUseRadiusFallbackForNationalParkMountainWithoutBoundary() throws {
        let seoraksan = try XCTUnwrap(MountainStore.load().first { $0.id == "seoraksan" })

        let overlay = AlbumMapBoundaryOverlay.resolve(
            for: seoraksan,
            mountainBoundaries: [],
            nationalParkBoundaries: []
        )

        XCTAssertEqual(overlay.sourceKind, .nationalParkBoundary)
        XCTAssertEqual(overlay.displayName, seoraksan.nationalParkName)
        XCTAssertTrue(overlay.rings.isEmpty)
    }

    func testAlbumMapBoundaryResolverFallsBackToMatchingRadius() throws {
        let mountain = Mountain(
            id: "radius-only",
            name: "반경 산",
            latitude: 36.0,
            longitude: 128.0,
            matchingRadiusMeters: 10_000,
            isNationalPark: false,
            isBlackYak100: false,
            characterAssetName: nil,
            flagshipSpeciesName: nil
        )

        let overlay = AlbumMapBoundaryOverlay.resolve(
            for: mountain,
            mountainBoundaries: [],
            nationalParkBoundaries: []
        )
        let ring = try XCTUnwrap(overlay.rings.first)

        XCTAssertEqual(overlay.sourceKind, .radiusFallback)
        XCTAssertEqual(overlay.displayName, "반경 산 인식 범위")
        XCTAssertEqual(ring.count, 97)
        XCTAssertEqual(ring.first, ring.last)
    }

    func testBundledMountainCourseSamplesHaveMappableCoordinates() {
        let courses = MountainCourseStore.load()
        let mountainIDs = Set(MountainStore.load().map(\.id))

        XCTAssertFalse(courses.isEmpty)
        XCTAssertTrue(courses.allSatisfy { mountainIDs.contains($0.mountainId) })
        XCTAssertTrue(courses.allSatisfy { !$0.name.isEmpty })
        XCTAssertTrue(courses.allSatisfy { !$0.sources.isEmpty })
        XCTAssertTrue(courses.allSatisfy { $0.routePoints.count >= 2 || $0.mapWaypoints.count >= 2 })
        XCTAssertGreaterThanOrEqual(courses.filter { $0.sourceQuality == .officialTrack }.count, 3)
        XCTAssertTrue(courses
            .filter { $0.sourceQuality == .officialTrack }
            .allSatisfy { $0.routePoints.count >= 20 })
        XCTAssertTrue(courses
            .filter { $0.sourceQuality == .officialTrack }
            .allSatisfy { course in
                zip(course.routePoints, course.routePoints.dropFirst())
                    .allSatisfy { routeDistance(from: $0.0, to: $0.1) < 400 }
            })
        XCTAssertTrue(courses
            .filter { $0.sourceQuality == .officialTrack }
            .allSatisfy { course in
                course.mapWaypoints.allSatisfy { waypoint in
                    let nearestDistance = course.routePoints
                        .map { routeDistance(from: $0, to: waypoint.coordinate) }
                        .min() ?? .greatestFiniteMagnitude
                    return nearestDistance < 20
                }
            })
        XCTAssertTrue(courses.allSatisfy { course in
            course.mapWaypoints.allSatisfy { waypoint in
                (33...39).contains(waypoint.coordinate.latitude)
                    && (124...132).contains(waypoint.coordinate.longitude)
            }
        })
        XCTAssertTrue(courses.allSatisfy { course in
            course.routePoints.allSatisfy { coordinate in
                (33...39).contains(coordinate.latitude)
                    && (124...132).contains(coordinate.longitude)
            }
        })

        let seoraksanCourse = courses.first { $0.id == "seoraksan-osaek-daechongbong" }
        XCTAssertEqual(seoraksanCourse?.elevationGainMeters, 1205)
        XCTAssertEqual(seoraksanCourse?.minElevationMeters, 460)
        XCTAssertEqual(seoraksanCourse?.maxElevationMeters, 1694)
        XCTAssertEqual(seoraksanCourse?.elevationProfile?.count, seoraksanCourse?.routePoints.count)
        XCTAssertTrue(seoraksanCourse?.elevationProfile?.allSatisfy { point in
            point.distanceKm >= 0 && point.elevationMeters > 0
        } == true)
        let seoraksanElevationDistances = seoraksanCourse?.elevationProfile?.map(\.distanceKm) ?? []
        XCTAssertTrue(zip(seoraksanElevationDistances, seoraksanElevationDistances.dropFirst()).allSatisfy { $0 <= $1 })
    }

    func testPhotoInsidePalgongsanRadiusMatchesPalgongsan() {
        let service = MountainMatchingService(mountains: MountainStore.fallbackMountains)

        let match = service.nearestMatch(to: Coordinate(latitude: 36.0166, longitude: 128.6951))

        XCTAssertEqual(match?.mountain.id, "palgongsan")
    }

    func testRepresentativePhotoPrefersClearSummitMarkerOverPersonWeight() {
        let selectedID = RepresentativePhotoRanker.selectedCoverID(
            from: [
                RepresentativePhotoCandidate(
                    id: "first",
                    index: 0,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: false, hasPerson: false, textScore: 0)
                ),
                RepresentativePhotoCandidate(
                    id: "summit",
                    index: 1,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: true, hasPerson: false, textScore: 5)
                ),
                RepresentativePhotoCandidate(
                    id: "summit-person",
                    index: 2,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: true, hasPerson: true, textScore: 4)
                )
            ],
            fallbackID: "first"
        )

        XCTAssertEqual(selectedID, "summit")
    }

    func testRepresentativePhotoPrefersSummitMarkerOverFirstPhoto() {
        let selectedID = RepresentativePhotoRanker.selectedCoverID(
            from: [
                RepresentativePhotoCandidate(
                    id: "first",
                    index: 0,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: false, hasPerson: false, textScore: 0)
                ),
                RepresentativePhotoCandidate(
                    id: "summit",
                    index: 1,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: true, hasPerson: false, textScore: 3)
                )
            ],
            fallbackID: "first"
        )

        XCTAssertEqual(selectedID, "summit")
    }

    func testCoreMLSummitMarkerClassifierRecognizesActualSummitMarkerPhoto() throws {
        let bundle = Bundle(for: MatchingAndGroupingTests.self)
        let imageURL = try XCTUnwrap(bundle.url(
            forResource: "cheonmasan_summit_marker_holdout",
            withExtension: "jpg"
        ))
        let image = try XCTUnwrap(UIImage(contentsOfFile: imageURL.path))

        let prediction = CoreMLPhotoSceneAnalyzer(bundle: .main).predict(image: image)

        XCTAssertTrue(prediction.isModelAvailable)
        XCTAssertGreaterThan(prediction.summitMarkerConfidence, 0.78)
        XCTAssertLessThan(prediction.nonHikingConfidence, 0.25)
    }

    func testRepresentativePhotoFallsBackToFirstLoadablePhoto() {
        let selectedID = RepresentativePhotoRanker.selectedCoverID(
            from: [
                RepresentativePhotoCandidate(
                    id: "first-loadable",
                    index: 1,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: false, hasPerson: true, textScore: 0)
                ),
                RepresentativePhotoCandidate(
                    id: "second-loadable",
                    index: 2,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: false, hasPerson: false, textScore: 0)
                )
            ],
            fallbackID: "original-first"
        )

        XCTAssertEqual(selectedID, "first-loadable")
    }

    func testSinglePhotoAlbumWithoutSummitEvidenceIsFiltered() {
        let record = makeRecord(photoIDs: ["only"])
        let shouldKeep = RepresentativePhotoAlbumFilter.shouldKeep(
            record: record,
            candidates: [
                RepresentativePhotoCandidate(
                    id: "only",
                    index: 0,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: false, hasPerson: true, textScore: 0)
                )
            ]
        )

        XCTAssertFalse(shouldKeep)
    }

    func testSinglePhotoAlbumWithSummitEvidenceIsKept() {
        let record = makeRecord(photoIDs: ["summit"])
        let shouldKeep = RepresentativePhotoAlbumFilter.shouldKeep(
            record: record,
            candidates: [
                RepresentativePhotoCandidate(
                    id: "summit",
                    index: 0,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: true, hasPerson: false, textScore: 4)
                )
            ]
        )

        XCTAssertTrue(shouldKeep)
    }

    func testLargerAlbumIsKeptWithoutSummitEvidence() {
        let record = makeRecord(photoIDs: ["first", "second", "third", "fourth"])
        let shouldKeep = RepresentativePhotoAlbumFilter.shouldKeep(
            record: record,
            candidates: [
                RepresentativePhotoCandidate(
                    id: "first",
                    index: 0,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: false, hasPerson: false, textScore: 0)
                )
            ]
        )

        XCTAssertTrue(shouldKeep)
    }

    func testSparseDriveByAlbumWithoutHikeEvidenceIsFiltered() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let record = makeRecord(
            photoIDs: ["first", "second"],
            startDate: start,
            endDate: start.addingTimeInterval(8 * 60)
        )
        let shouldKeep = RepresentativePhotoAlbumFilter.shouldKeep(
            record: record,
            candidates: [
                RepresentativePhotoCandidate(
                    id: "first",
                    index: 0,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: false, hasPerson: false, textScore: 0)
                ),
                RepresentativePhotoCandidate(
                    id: "second",
                    index: 1,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: false, hasPerson: false, textScore: 0)
                )
            ]
        )

        XCTAssertFalse(shouldKeep)
    }

    func testSparseAlbumWithSummitEvidenceIsKept() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let record = makeRecord(
            photoIDs: ["first", "summit"],
            startDate: start,
            endDate: start.addingTimeInterval(5 * 60)
        )
        let shouldKeep = RepresentativePhotoAlbumFilter.shouldKeep(
            record: record,
            candidates: [
                RepresentativePhotoCandidate(
                    id: "summit",
                    index: 1,
                    analysis: RepresentativePhotoAnalysis(hasSummitMarker: true, hasPerson: false, textScore: 5)
                )
            ]
        )

        XCTAssertTrue(shouldKeep)
    }

    func testRepresentativePhotoSamplerCoversFullTripTimeline() {
        let identifiers = (0..<120).map { "photo-\($0)" }

        let samples = RepresentativePhotoSampler.samples(from: identifiers, limit: 5)

        XCTAssertEqual(samples.map(\.id), [
            "photo-0",
            "photo-30",
            "photo-60",
            "photo-89",
            "photo-119"
        ])
        XCTAssertEqual(samples.map(\.index), [0, 30, 60, 89, 119])
    }

    func testNearestMountainWinsWhenRadiiOverlap() {
        let near = Mountain(
            id: "near",
            name: "가까운 산",
            latitude: 36.0,
            longitude: 128.0,
            matchingRadiusMeters: 20_000,
            isNationalPark: false,
            isBlackYak100: false,
            characterAssetName: nil,
            flagshipSpeciesName: nil
        )
        let far = Mountain(
            id: "far",
            name: "먼 산",
            latitude: 36.1,
            longitude: 128.1,
            matchingRadiusMeters: 20_000,
            isNationalPark: false,
            isBlackYak100: false,
            characterAssetName: nil,
            flagshipSpeciesName: nil
        )
        let service = MountainMatchingService(mountains: [far, near])

        let match = service.nearestMatch(to: Coordinate(latitude: 36.001, longitude: 128.001))

        XCTAssertEqual(match?.mountain.id, "near")
    }

    func testPhotoOutsideEveryRadiusDoesNotMatch() {
        let service = MountainMatchingService(mountains: MountainStore.fallbackMountains)

        let match = service.nearestMatch(to: Coordinate(latitude: 37.5665, longitude: 126.9780))

        XCTAssertNil(match)
    }

    func testPhotosWithinFortyEightHoursCreateSingleRecord() {
        let mountain = MountainStore.fallbackMountains[2]
        let service = HikeGroupingService(
            matcher: MountainMatchingService(mountains: [mountain]),
            groupingGap: 48 * 60 * 60
        )
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let photos = [
            PhotoMetadata(id: "one", creationDate: start, coordinate: mountain.coordinate),
            PhotoMetadata(id: "two", creationDate: start.addingTimeInterval(47 * 60 * 60), coordinate: mountain.coordinate)
        ]

        let result = service.group(photos)

        XCTAssertEqual(result.records.count, 1)
        XCTAssertEqual(result.records.first?.photoLocalIdentifiers, ["one", "two"])
    }

    func testCoverPhotoPrefersPhotoClosestToMountainPeak() {
        let mountain = Mountain(
            id: "cover-peak",
            name: "대표 산",
            latitude: 36.0,
            longitude: 128.0,
            matchingRadiusMeters: 20_000,
            isNationalPark: false,
            isBlackYak100: false,
            characterAssetName: nil,
            flagshipSpeciesName: nil
        )
        let service = HikeGroupingService(
            matcher: MountainMatchingService(mountains: [mountain]),
            groupingGap: 48 * 60 * 60
        )
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let photos = [
            PhotoMetadata(
                id: "trailhead",
                creationDate: start,
                coordinate: Coordinate(latitude: 36.03, longitude: 128.03)
            ),
            PhotoMetadata(
                id: "summit",
                creationDate: start.addingTimeInterval(60 * 60),
                coordinate: Coordinate(latitude: 36.0001, longitude: 128.0001)
            ),
            PhotoMetadata(
                id: "descent",
                creationDate: start.addingTimeInterval(2 * 60 * 60),
                coordinate: Coordinate(latitude: 36.02, longitude: 128.02)
            )
        ]

        let result = service.group(photos)

        XCTAssertEqual(result.records.count, 1)
        XCTAssertEqual(result.records.first?.photoLocalIdentifiers, ["trailhead", "summit", "descent"])
        XCTAssertEqual(result.records.first?.coverPhotoID, "summit")
    }

    func testNationalParkMountainsShareSingleAlbumGroupingRecord() {
        let mainPeak = Mountain(
            id: "hanbit-main",
            name: "한빛",
            latitude: 36.0,
            longitude: 128.0,
            matchingRadiusMeters: 10_000,
            isNationalPark: true,
            nationalParkName: "한빛국립공원",
            isBlackYak100: true,
            characterAssetName: nil,
            flagshipSpeciesName: nil
        )
        let secondPeak = Mountain(
            id: "hanbit-second",
            name: "한빛 2봉",
            latitude: 36.04,
            longitude: 128.04,
            matchingRadiusMeters: 10_000,
            isNationalPark: true,
            nationalParkName: "한빛국립공원",
            isBlackYak100: true,
            characterAssetName: nil,
            flagshipSpeciesName: nil
        )
        let nationalParkBoundary = NationalParkBoundary(
            parkName: "한빛국립공원",
            sourceTitle: "test",
            sourceURL: "test",
            sourceQuality: "test",
            createdYMD: "20260609",
            bounds: .init(
                minLatitude: 35.95,
                maxLatitude: 36.05,
                minLongitude: 127.95,
                maxLongitude: 128.05
            ),
            rings: [[
                Coordinate(latitude: 35.95, longitude: 127.95),
                Coordinate(latitude: 36.05, longitude: 127.95),
                Coordinate(latitude: 36.05, longitude: 128.05),
                Coordinate(latitude: 35.95, longitude: 128.05),
                Coordinate(latitude: 35.95, longitude: 127.95)
            ]]
        )
        let service = HikeGroupingService(
            matcher: MountainMatchingService(mountains: [secondPeak, mainPeak], nationalParkBoundaries: [nationalParkBoundary])
        )
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let photos = [
            PhotoMetadata(id: "main", creationDate: start, coordinate: mainPeak.coordinate),
            PhotoMetadata(id: "second", creationDate: start.addingTimeInterval(60 * 60), coordinate: secondPeak.coordinate)
        ]

        let result = service.group(photos)

        XCTAssertEqual(result.records.count, 1)
        XCTAssertEqual(result.records.first?.mountain.id, "hanbit-main")
        XCTAssertEqual(result.records.first?.mountain.albumGroupingID, "nationalPark:한빛국립공원")
        XCTAssertEqual(result.records.first?.photoLocalIdentifiers, ["main", "second"])
    }

    func testPhotosBeyondFortyEightHoursSplitRecords() {
        let mountain = MountainStore.fallbackMountains[1]
        let service = HikeGroupingService(
            matcher: MountainMatchingService(mountains: [mountain]),
            groupingGap: 48 * 60 * 60
        )
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let photos = [
            PhotoMetadata(id: "one", creationDate: start, coordinate: mountain.coordinate),
            PhotoMetadata(id: "two", creationDate: start.addingTimeInterval(49 * 60 * 60), coordinate: mountain.coordinate)
        ]

        let result = service.group(photos)

        XCTAssertEqual(result.records.count, 2)
    }

    func testGroupedOfficialCourseScoresAsAutoReadyCandidate() throws {
        let mountains = MountainStore.load()
        let course = try XCTUnwrap(MountainCourseStore.load().first { $0.id == "gwanaksan-official-summit-route" })
        let mountain = try XCTUnwrap(mountains.first { $0.id == course.mountainId })
        let routePoints = sampledCoordinates(course.routePoints, count: 24)
        let photos = makePhotos(
            coordinates: routePoints,
            durationMinutes: try XCTUnwrap(course.durationMinutes)
        )
        let grouping = HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        let result = grouping.group(photos)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: result.records, photos: photos).first)

        XCTAssertEqual(result.records.count, 1)
        XCTAssertEqual(item.decision, .autoReady)
    }

    func testGroupedMountainRoadDriveDoesNotScoreAsAutoReadyCandidate() throws {
        let mountain = try XCTUnwrap(MountainStore.load().first { $0.id == "hambaeksan" })
        let photoCount = 24
        let coordinates = (0..<photoCount).map { index in
            let progress = Double(index) / Double(max(1, photoCount - 1))
            let roadCurve = sin(progress * 4 * Double.pi) * 0.0012

            return Coordinate(
                latitude: mountain.latitude + 0.030 - 0.029 * progress,
                longitude: mountain.longitude - 0.002 + 0.002 * progress + roadCurve
            )
        }
        let photos = makePhotos(coordinates: coordinates, durationMinutes: 85)
        let grouping = HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        let result = grouping.group(photos)

        let item = try XCTUnwrap(HikeCandidateExperimentScorer.score(records: result.records, photos: photos).first)

        XCTAssertEqual(result.records.count, 1)
        XCTAssertNotEqual(item.decision, .autoReady)
    }

    func testMissingLocationAndDateAreExcludedFromGrouping() {
        let mountain = MountainStore.fallbackMountains[0]
        let service = HikeGroupingService(matcher: MountainMatchingService(mountains: [mountain]))
        let photos = [
            PhotoMetadata(id: "missing-date", creationDate: nil, coordinate: mountain.coordinate),
            PhotoMetadata(id: "missing-location", creationDate: .now, coordinate: nil)
        ]

        let result = service.group(photos)

        XCTAssertTrue(result.records.isEmpty)
        XCTAssertEqual(result.photosWithoutDateCount, 1)
        XCTAssertEqual(result.photosWithoutLocationCount, 1)
    }

    private func makeRecord(
        photoIDs: [String],
        startDate: Date = Date(timeIntervalSince1970: 1_700_000_000),
        endDate: Date = Date(timeIntervalSince1970: 1_700_000_000)
    ) -> HikeRecord {
        let mountain = MountainStore.fallbackMountains[0]
        return HikeRecord(
            id: UUID(),
            mountain: mountain,
            startDate: startDate,
            endDate: endDate,
            photoLocalIdentifiers: photoIDs,
            coverPhotoID: photoIDs.first ?? "",
            characterAssetName: mountain.characterAssetName
        )
    }

    private func routeDistance(from start: Coordinate, to end: Coordinate) -> Double {
        let radius = 6_371_000.0
        let startLatitude = start.latitude * .pi / 180
        let startLongitude = start.longitude * .pi / 180
        let endLatitude = end.latitude * .pi / 180
        let endLongitude = end.longitude * .pi / 180
        let latitudeDelta = endLatitude - startLatitude
        let longitudeDelta = endLongitude - startLongitude
        let haversine = sin(latitudeDelta / 2) * sin(latitudeDelta / 2)
            + cos(startLatitude) * cos(endLatitude)
            * sin(longitudeDelta / 2) * sin(longitudeDelta / 2)
        return 2 * radius * asin(sqrt(haversine))
    }

    private func makePhotos(
        coordinates: [Coordinate],
        durationMinutes: Int
    ) -> [PhotoMetadata] {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let lastIndex = max(1, coordinates.count - 1)

        return coordinates.enumerated().map { index, coordinate in
            let progress = Double(index) / Double(lastIndex)
            return PhotoMetadata(
                id: "grouped-photo-\(index)",
                creationDate: start.addingTimeInterval(TimeInterval(durationMinutes * 60) * progress),
                coordinate: coordinate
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
}
