import Foundation

struct StaticSantagoExpansionService: SantagoExpansionServicing {
    let mountains: [Mountain]
    private let courses: [MountainCourse]

    init(mountains: [Mountain], courses: [MountainCourse] = MountainCourseStore.load()) {
        self.mountains = mountains
        self.courses = courses
    }

    func snapshot(for records: [HikeRecord]) async -> MountainExpansionSnapshot {
        makeSnapshot(for: records)
    }

    func makeSnapshot(for records: [HikeRecord]) -> MountainExpansionSnapshot {
        let visitedMountainIDs = Set(records.map { $0.mountain.id })
        let guides = mountains.map { mountain in
            MountainGuide(
                mountain: mountain,
                profile: profile(for: mountain),
                weather: weather(for: mountain),
                accessControl: accessControl(for: mountain),
                transitParking: transitParking(for: mountain),
                courses: courses(for: mountain)
            )
        }

        return MountainExpansionSnapshot(
            guides: guides,
            challengeSummary: challengeSummary(for: records, visitedMountainIDs: visitedMountainIDs),
            nationalParkCodex: nationalParkCodex(visitedMountainIDs: visitedMountainIDs),
            characterCollection: characterCollection(visitedMountainIDs: visitedMountainIDs)
        )
    }

    private func profile(for mountain: Mountain) -> MountainProfile {
        let fallbackRegionName = mountain.regionName ?? "대한민국"
        let fallbackElevation = mountain.elevationMeters ?? 0
        let fallbackTrailName = mountain.primaryTrailName
            ?? mountain.certificationPeakName.map { "\($0) 인증 권역" }
            ?? "대표 인증 권역"
        let fallbackSummary = MountainDescriptionCatalog.story(for: mountain)

        return MountainProfile(
            regionName: fallbackRegionName,
            elevationMeters: fallbackElevation,
            primaryTrailName: fallbackTrailName,
            featurePoint: MountainDescriptionCatalog.featurePoint(for: mountain),
            summary: fallbackSummary,
            sourceDescription: MountainDescriptionCatalog.sourceDescription(for: mountain),
            sourceReferences: MountainDescriptionCatalog.sourceReferences(for: mountain)
        )
    }

    private func weather(for mountain: Mountain) -> MountainWeatherSnapshot {
        let observedAt = fixedDate(year: 2026, month: 5, day: 16, hour: 9)

        switch mountain.id {
        case "palgongsan":
            return MountainWeatherSnapshot(
                condition: .sunny,
                temperatureCelsius: 18,
                precipitationChance: 10,
                windDescription: "능선 약한 바람",
                sourceDescription: "산타고 산별 기본 날씨",
                observedAt: observedAt
            )
        case "gayasan":
            return MountainWeatherSnapshot(
                condition: .cloudy,
                temperatureCelsius: 16,
                precipitationChance: 30,
                windDescription: "골짜기 바람 주의",
                sourceDescription: "산타고 산별 기본 날씨",
                observedAt: observedAt
            )
        case "seoraksan":
            return MountainWeatherSnapshot(
                condition: .cloudy,
                temperatureCelsius: 11,
                precipitationChance: 40,
                windDescription: "고지대 강풍 가능",
                sourceDescription: "산타고 산별 기본 날씨",
                observedAt: observedAt
            )
        default:
            return MountainWeatherSnapshot(
                condition: .unknown,
                temperatureCelsius: 0,
                precipitationChance: 0,
                windDescription: "실시간 연동 전",
                sourceDescription: "실시간 날씨 연동 예정",
                observedAt: observedAt
            )
        }
    }

    private func accessControl(for mountain: Mountain) -> AccessControlSnapshot {
        let updatedAt = fixedDate(year: 2026, month: 5, day: 16, hour: 8)

        switch mountain.id {
        case "seoraksan":
            return AccessControlSnapshot(
                status: .caution,
                title: "탐방 전 확인",
                message: "고지대 날씨와 구간별 통제 공지를 확인하세요.",
                sourceDescription: "산타고 산행 안내",
                updatedAt: updatedAt
            )
        default:
            return AccessControlSnapshot(
                status: .unknown,
                title: "현장 확인",
                message: "입산 통제는 공식 공지와 현장 안내를 확인하세요.",
                sourceDescription: "공식 입산 안내 연동 예정",
                updatedAt: updatedAt
            )
        }
    }

    private func transitParking(for mountain: Mountain) -> TransitParkingInfo {
        switch mountain.id {
        case "palgongsan":
            TransitParkingInfo(
                publicTransitSummary: "대구 도심 버스 연계",
                parkingSummary: "동화사 권역 주차장 기준",
                arrivalTip: "주말 오전에는 도착 시간을 여유 있게 잡으세요.",
                sourceDescription: "산타고 교통/주차 안내"
            )
        case "gayasan":
            TransitParkingInfo(
                publicTransitSummary: "합천 · 성주 방면 버스 연계",
                parkingSummary: "해인사 탐방 권역 주차장 기준",
                arrivalTip: "사찰 방문객이 많은 날은 주차 혼잡을 고려하세요.",
                sourceDescription: "산타고 교통/주차 안내"
            )
        case "seoraksan":
            TransitParkingInfo(
                publicTransitSummary: "속초 시내버스 연계",
                parkingSummary: "소공원 주차장 기준",
                arrivalTip: "성수기에는 대중교통 이동을 우선 검토하세요.",
                sourceDescription: "산타고 교통/주차 안내"
            )
        default:
            TransitParkingInfo(
                publicTransitSummary: "\(mountain.regionName ?? "해당 지역") 주요 터미널/역에서 들머리 교통편 확인",
                parkingSummary: "\(mountain.name) 주요 들머리 주차장 확인",
                arrivalTip: "주말과 성수기에는 주차 혼잡을 먼저 확인하세요.",
                sourceDescription: "산별 교통/주차 데이터 연동 예정"
            )
        }
    }

    private func courses(for mountain: Mountain) -> [MountainCourse] {
        courses
            .filter { $0.mountainId == mountain.id }
            .sorted { lhs, rhs in
                switch (lhs.distanceKm, rhs.distanceKm) {
                case let (.some(lhsDistance), .some(rhsDistance)):
                    return lhsDistance < rhsDistance
                case (.some, .none):
                    return true
                case (.none, .some):
                    return false
                case (.none, .none):
                    return lhs.name < rhs.name
                }
            }
    }

    private func challengeSummary(
        for records: [HikeRecord],
        visitedMountainIDs: Set<String>
    ) -> ChallengeSummary {
        let blackYakMountains = mountains.filter(\.isBlackYak100)
        let nationalParkMountains = mountains.filter(\.isNationalPark)
        let collectedStampCount = characterCollection(visitedMountainIDs: visitedMountainIDs)
            .filter(\.isCollected)
            .count
        let totalPhotoCount = records.reduce(0) { $0 + $1.photoCount }

        return ChallengeSummary(
            blackYakProgress: ProgressMetric(
                completedCount: visitedCount(in: blackYakMountains, visitedMountainIDs: visitedMountainIDs),
                totalCount: blackYakMountains.count
            ),
            nationalParkProgress: ProgressMetric(
                completedCount: visitedCount(in: nationalParkMountains, visitedMountainIDs: visitedMountainIDs),
                totalCount: nationalParkMountains.count
            ),
            stampProgress: ProgressMetric(
                completedCount: collectedStampCount,
                totalCount: blackYakMountains.count
            ),
            activeChallenges: [
                PersonalChallenge(
                    id: "first-album",
                    title: "첫 산행 앨범",
                    description: "자동으로 만들어진 산행 앨범 1개",
                    iconName: "sparkles",
                    progress: ProgressMetric(completedCount: min(records.count, 1), totalCount: 1)
                ),
                PersonalChallenge(
                    id: "blackyak-ten",
                    title: "100대 명산 10좌",
                    description: "100대 명산 앨범 10곳 모으기",
                    iconName: "mountain.2.fill",
                    progress: ProgressMetric(
                        completedCount: min(visitedCount(in: blackYakMountains, visitedMountainIDs: visitedMountainIDs), 10),
                        totalCount: 10
                    )
                ),
                PersonalChallenge(
                    id: "thirty-photos",
                    title: "사진 30장",
                    description: "산행 사진 30장 이상 쌓기",
                    iconName: "photo.stack",
                    progress: ProgressMetric(completedCount: min(totalPhotoCount, 30), totalCount: 30)
                )
            ]
        )
    }

    private func nationalParkCodex(visitedMountainIDs: Set<String>) -> [NationalParkCodexEntry] {
        mountains
            .filter(\.isNationalPark)
            .map { mountain in
                NationalParkCodexEntry(
                    mountain: mountain,
                    parkName: mountain.nationalParkName ?? "\(mountain.name) 국립공원",
                    shortNote: "산행 기록이 생기면 국립공원 도감에 차곡차곡 채워집니다.",
                    isUnlocked: visitedMountainIDs.contains(mountain.id)
                )
            }
    }

    private func characterCollection(visitedMountainIDs: Set<String>) -> [CharacterStamp] {
        mountains
            .filter(\.isBlackYak100)
            .map { mountain in
                CharacterStamp(
                    mountain: mountain,
                    displayName: mountain.flagshipSpeciesName ?? mountain.name,
                    isCollected: visitedMountainIDs.contains(mountain.id)
                )
            }
    }

    private func visitedCount(in mountains: [Mountain], visitedMountainIDs: Set<String>) -> Int {
        mountains.filter { visitedMountainIDs.contains($0.id) }.count
    }

    private func fixedDate(year: Int, month: Int, day: Int, hour: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current

        return calendar.date(from: DateComponents(
            year: year,
            month: month,
            day: day,
            hour: hour
        )) ?? Date(timeIntervalSince1970: 0)
    }
}
