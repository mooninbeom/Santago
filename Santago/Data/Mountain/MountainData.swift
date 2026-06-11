import CoreLocation
import Foundation

struct UserDefaultsMountainSearchHistoryRepository: MountainSearchHistoryRepository {
    private let defaults: UserDefaults
    private let key = "santago.mountainSearch.recentGuideIDs"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadRecentGuideIDs() -> [String] {
        defaults.stringArray(forKey: key) ?? []
    }

    func saveRecentGuideIDs(_ guideIDs: [String]) {
        defaults.set(guideIDs, forKey: key)
    }
}

enum MountainStore {
    static func load(bundle: Bundle = .main) -> [Mountain] {
        guard let url = bundle.url(forResource: "mountains", withExtension: "json") else {
            return fallbackMountains
        }

        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder()
                .decode([Mountain].self, from: data)
                .sorted { ($0.blackYak100Order ?? Int.max) < ($1.blackYak100Order ?? Int.max) }
        } catch {
            return fallbackMountains
        }
    }

    static let fallbackMountains: [Mountain] = [
        Mountain(
            id: "palgongsan",
            blackYak100Order: 92,
            name: "팔공산",
            regionName: "경북",
            latitude: 36.0165,
            longitude: 128.6952,
            matchingRadiusMeters: 9_000,
            elevationMeters: 1193,
            certificationPeakName: "비로봉",
            address: "경상북도 칠곡군, 군위군, 영천시, 경산시, 대구광역시 동구",
            primaryTrailName: "비로봉 인증 권역",
            summary: "팔공산국립공원 안에서 비로봉 인증 지점을 중심으로 산행 사진을 정리해요.",
            isNationalPark: true,
            nationalParkName: "팔공산국립공원",
            isBlackYak100: true,
            characterAssetName: "character_palgongsan_dambi",
            flagshipSpeciesName: "담비",
            sourceReference: "BlackYak BAC 명산100 공개 목록, 100mountain 표, OpenStreetMap/Nominatim 좌표 후보 및 산별 보정 데이터"
        ),
        Mountain(
            id: "gayasan",
            blackYak100Order: 99,
            name: "가야산",
            regionName: "경남",
            latitude: 35.82313,
            longitude: 128.1208,
            matchingRadiusMeters: 10_000,
            elevationMeters: 1430,
            certificationPeakName: "우두봉",
            address: "경상남도 합천군, 경상북도 성주군",
            primaryTrailName: "우두봉 인증 권역",
            summary: "가야산국립공원 안에서 우두봉 인증 지점을 중심으로 산행 사진을 정리해요.",
            isNationalPark: true,
            nationalParkName: "가야산국립공원",
            isBlackYak100: true,
            characterAssetName: "character_gayasan_wildcat",
            flagshipSpeciesName: "삵",
            sourceReference: "BlackYak BAC 명산100 공개 목록, 100mountain 표, OpenStreetMap/Nominatim 좌표 후보 및 산별 보정 데이터"
        ),
        Mountain(
            id: "seoraksan",
            blackYak100Order: 32,
            name: "설악산",
            regionName: "강원",
            latitude: 38.1194565385,
            longitude: 128.4653249205,
            matchingRadiusMeters: 15_000,
            elevationMeters: 1708,
            certificationPeakName: "대청봉",
            address: "강원도 인제군, 속초시, 양양군",
            primaryTrailName: "대청봉 인증 권역",
            summary: "설악산국립공원 안에서 대청봉 인증 지점을 중심으로 산행 사진을 정리해요.",
            isNationalPark: true,
            nationalParkName: "설악산국립공원",
            isBlackYak100: true,
            characterAssetName: "character_seoraksan_goral",
            flagshipSpeciesName: "산양",
            sourceReference: "BlackYak BAC 명산100 공개 목록, 100mountain 표, OpenStreetMap/Nominatim 좌표 후보 및 산별 보정 데이터"
        )
    ]
}

struct MountainMatch: Equatable {
    let mountain: Mountain
    let distanceMeters: CLLocationDistance
}

struct MountainMatchingService {
    let mountains: [Mountain]
    private let courseCorridorMeters: CLLocationDistance = 350
    private let nationalParkBoundariesByName: [String: NationalParkBoundary]
    private let mountainBoundariesByMountainID: [String: MountainBoundary]
    private let courseRoutesByMountainID: [String: [[Coordinate]]]

    init(
        mountains: [Mountain],
        nationalParkBoundaries: [NationalParkBoundary] = NationalParkBoundaryStore.load(),
        mountainBoundaries: [MountainBoundary] = MountainBoundaryStore.load(),
        mountainCourses: [MountainCourse] = MountainCourseStore.load()
    ) {
        self.mountains = mountains
        nationalParkBoundariesByName = Dictionary(
            uniqueKeysWithValues: nationalParkBoundaries.map { ($0.parkName, $0) }
        )
        mountainBoundariesByMountainID = Dictionary(
            uniqueKeysWithValues: mountainBoundaries.map { ($0.mountainId, $0) }
        )
        courseRoutesByMountainID = Dictionary(grouping: mountainCourses, by: \.mountainId)
            .mapValues { courses in
                courses
                    .map { course in
                        course.routePoints.count >= 2
                            ? course.routePoints
                            : course.mapWaypoints.map(\.coordinate)
                    }
                    .filter { $0.count >= 2 }
            }
    }

    func nearestMatch(to coordinate: Coordinate) -> MountainMatch? {
        let photoLocation = coordinate.location

        return mountains
            .compactMap { mountain -> MountainMatch? in
                let distance = photoLocation.distance(from: mountain.coordinate.location)
                let courseDistance = nearestKnownCourseDistance(to: coordinate, mountainID: mountain.id)
                let isNearKnownCourse = courseDistance <= courseCorridorMeters
                if let nationalParkName = mountain.normalizedNationalParkName {
                    guard let boundary = nationalParkBoundariesByName[nationalParkName] else {
                        return nil
                    }

                    guard boundary.contains(coordinate) || isNearKnownCourse else {
                        return nil
                    }
                } else if let boundary = mountainBoundariesByMountainID[mountain.id] {
                    guard boundary.contains(coordinate) || isNearKnownCourse else {
                        return nil
                    }
                } else {
                    guard distance <= mountain.matchingRadiusMeters || isNearKnownCourse else {
                        return nil
                    }
                }
                return MountainMatch(
                    mountain: mountain,
                    distanceMeters: isNearKnownCourse ? courseDistance : distance
                )
            }
            .min { $0.distanceMeters < $1.distanceMeters }
    }

    private func nearestKnownCourseDistance(
        to coordinate: Coordinate,
        mountainID: String
    ) -> CLLocationDistance {
        guard let routes = courseRoutesByMountainID[mountainID] else {
            return .greatestFiniteMagnitude
        }

        let location = coordinate.location
        var nearestDistance = CLLocationDistance.greatestFiniteMagnitude

        for route in routes {
            for routeCoordinate in route {
                nearestDistance = min(nearestDistance, location.distance(from: routeCoordinate.location))
            }
        }

        return nearestDistance
    }
}

struct HikeGroupingService {
    let matcher: MountainMatchingService
    let groupingGap: TimeInterval
    private let albumMountainByGroupingID: [String: Mountain]

    init(matcher: MountainMatchingService, groupingGap: TimeInterval = 48 * 60 * 60) {
        self.matcher = matcher
        self.groupingGap = groupingGap
        albumMountainByGroupingID = Self.albumMountainsByGroupingID(from: matcher.mountains)
    }

    func group(_ photos: [PhotoMetadata]) -> HikeGroupingResult {
        var photosByMountain: [String: (mountain: Mountain, photos: [PhotoMetadata])] = [:]
        var photosWithoutLocationCount = 0
        var photosWithoutDateCount = 0
        var unmatchedLocationPhotoCount = 0
        var matchedPhotoCount = 0

        for photo in photos {
            guard photo.creationDate != nil else {
                photosWithoutDateCount += 1
                continue
            }

            guard let coordinate = photo.coordinate else {
                photosWithoutLocationCount += 1
                continue
            }

            guard let match = matcher.nearestMatch(to: coordinate) else {
                unmatchedLocationPhotoCount += 1
                continue
            }

            matchedPhotoCount += 1
            let groupingID = match.mountain.albumGroupingID
            let albumMountain = albumMountainByGroupingID[groupingID] ?? match.mountain
            var group = photosByMountain[groupingID] ?? (albumMountain, [])
            group.photos.append(photo)
            photosByMountain[groupingID] = group
        }

        let records = photosByMountain
            .values
            .flatMap { makeRecords(for: $0.mountain, photos: $0.photos) }
            .sorted { $0.startDate > $1.startDate }

        return HikeGroupingResult(
            records: records,
            photosWithoutLocationCount: photosWithoutLocationCount,
            photosWithoutDateCount: photosWithoutDateCount,
            unmatchedLocationPhotoCount: unmatchedLocationPhotoCount,
            matchedPhotoCount: matchedPhotoCount
        )
    }

    private func makeRecords(for mountain: Mountain, photos: [PhotoMetadata]) -> [HikeRecord] {
        let sortedPhotos = photos.sorted {
            guard let lhsDate = $0.creationDate, let rhsDate = $1.creationDate else {
                return $0.id < $1.id
            }
            return lhsDate < rhsDate
        }

        var records: [HikeRecord] = []
        var currentGroup: [PhotoMetadata] = []

        for photo in sortedPhotos {
            if let lastDate = currentGroup.last?.creationDate,
               let photoDate = photo.creationDate,
               photoDate.timeIntervalSince(lastDate) > groupingGap {
                records.append(makeRecord(for: mountain, photos: currentGroup))
                currentGroup = [photo]
            } else {
                currentGroup.append(photo)
            }
        }

        if !currentGroup.isEmpty {
            records.append(makeRecord(for: mountain, photos: currentGroup))
        }

        return records
    }

    private func makeRecord(for mountain: Mountain, photos: [PhotoMetadata]) -> HikeRecord {
        let dates = photos.compactMap(\.creationDate)
        let startDate = dates.min() ?? .now
        let endDate = dates.max() ?? startDate
        let identifiers = photos.map(\.id)
        let coverPhotoID = nearestPeakPhotoID(for: mountain, photos: photos) ?? identifiers.first ?? ""

        return HikeRecord(
            id: UUID(),
            mountain: mountain,
            startDate: startDate,
            endDate: endDate,
            photoLocalIdentifiers: identifiers,
            coverPhotoID: coverPhotoID,
            characterAssetName: mountain.isBlackYak100 ? mountain.characterAssetName : nil
        )
    }

    private func nearestPeakPhotoID(for mountain: Mountain, photos: [PhotoMetadata]) -> String? {
        let peakLocation = mountain.coordinate.location

        return photos.enumerated()
            .compactMap { index, photo -> (id: String, index: Int, distance: CLLocationDistance)? in
                guard let coordinate = photo.coordinate else {
                    return nil
                }

                return (
                    id: photo.id,
                    index: index,
                    distance: coordinate.location.distance(from: peakLocation)
                )
            }
            .min { lhs, rhs in
                if lhs.distance == rhs.distance {
                    return lhs.index < rhs.index
                }
                return lhs.distance < rhs.distance
            }?
            .id
    }

    private static func albumMountainsByGroupingID(from mountains: [Mountain]) -> [String: Mountain] {
        Dictionary(grouping: mountains, by: \.albumGroupingID)
            .compactMapValues(albumRepresentative(from:))
    }

    private static func albumRepresentative(from mountains: [Mountain]) -> Mountain? {
        guard let firstMountain = mountains.first else {
            return nil
        }

        guard let nationalParkName = firstMountain.normalizedNationalParkName else {
            return firstMountain
        }

        let baseName = nationalParkName
            .replacingOccurrences(of: "국립공원", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return mountains.first { $0.name == baseName }
            ?? mountains.sorted(by: compareAlbumRepresentatives).first
            ?? firstMountain
    }

    private static func compareAlbumRepresentatives(_ left: Mountain, _ right: Mountain) -> Bool {
        let leftOrder = left.blackYak100Order ?? Int.max
        let rightOrder = right.blackYak100Order ?? Int.max

        if leftOrder != rightOrder {
            return leftOrder < rightOrder
        }

        return left.name.localizedStandardCompare(right.name) == .orderedAscending
    }
}

extension HikeGroupingService: HikePhotoGrouping {}
