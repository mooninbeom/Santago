import Foundation

struct MountainExpansionSnapshot: Equatable {
    let guides: [MountainGuide]
    let challengeSummary: ChallengeSummary
    let nationalParkCodex: [NationalParkCodexEntry]
    let characterCollection: [CharacterStamp]

    static let empty = MountainExpansionSnapshot(
        guides: [],
        challengeSummary: .empty,
        nationalParkCodex: [],
        characterCollection: []
    )

    func guide(for mountain: Mountain) -> MountainGuide? {
        guides.first { $0.mountain.id == mountain.id }
    }
}

struct MountainGuide: Identifiable, Equatable {
    var id: String { mountain.id }

    let mountain: Mountain
    let profile: MountainProfile
    let weather: MountainWeatherSnapshot
    let accessControl: AccessControlSnapshot
    let transitParking: TransitParkingInfo
    let courses: [MountainCourse]
}

struct MountainProfile: Equatable {
    let regionName: String
    let elevationMeters: Int
    let primaryTrailName: String
    let featurePoint: String
    let summary: String
    let sourceDescription: String
    let sourceReferences: [MountainSourceReference]
}

struct MountainSourceReference: Identifiable, Equatable {
    let title: String
    let url: URL

    var id: String {
        url.absoluteString
    }
}

struct MountainWeatherSnapshot: Equatable {
    let condition: WeatherCondition
    let temperatureCelsius: Int
    let precipitationChance: Int
    let windDescription: String
    let sourceDescription: String
    let observedAt: Date

    var shortDisplayText: String {
        if condition == .unknown {
            return "날씨 연동 예정"
        }

        return "\(temperatureCelsius)° · 강수 \(precipitationChance)%"
    }

    var detailDisplayText: String {
        if condition == .unknown {
            return "실시간 날씨 연동 예정"
        }

        return "\(condition.title) · \(temperatureCelsius)° · 강수 \(precipitationChance)%"
    }
}

enum WeatherCondition: String, Equatable {
    case sunny
    case cloudy
    case rain
    case snow
    case unknown

    var title: String {
        switch self {
        case .sunny: "맑음"
        case .cloudy: "구름"
        case .rain: "비"
        case .snow: "눈"
        case .unknown: "확인 중"
        }
    }

    var symbolName: String {
        switch self {
        case .sunny: "sun.max.fill"
        case .cloudy: "cloud.fill"
        case .rain: "cloud.rain.fill"
        case .snow: "snowflake"
        case .unknown: "questionmark.circle"
        }
    }
}

struct AccessControlSnapshot: Equatable {
    let status: AccessControlStatus
    let title: String
    let message: String
    let sourceDescription: String
    let updatedAt: Date
}

enum AccessControlStatus: String, Equatable {
    case open
    case caution
    case closed
    case unknown

    var displayTitle: String {
        switch self {
        case .open: "정상"
        case .caution: "확인 필요"
        case .closed: "통제"
        case .unknown: "미확인"
        }
    }

    var symbolName: String {
        switch self {
        case .open: "checkmark.seal.fill"
        case .caution: "exclamationmark.triangle.fill"
        case .closed: "xmark.octagon.fill"
        case .unknown: "questionmark.circle.fill"
        }
    }
}

struct TransitParkingInfo: Equatable {
    let publicTransitSummary: String
    let parkingSummary: String
    let arrivalTip: String
    let sourceDescription: String
}

struct MountainCourse: Identifiable, Codable, Equatable {
    let id: String
    let mountainId: String
    let name: String
    let summary: String
    let difficulty: CourseDifficulty
    let distanceKm: Double?
    let durationMinutes: Int?
    let elevationGainMeters: Int?
    let elevationLossMeters: Int?
    let minElevationMeters: Int?
    let maxElevationMeters: Int?
    let elevationProfile: [CourseElevationPoint]?
    let elevationSource: MountainCourseSource?
    let startPoint: CourseWaypoint
    let endPoint: CourseWaypoint?
    let waypoints: [CourseWaypoint]
    let routePoints: [Coordinate]
    let sourceQuality: CourseSourceQuality
    let sources: [MountainCourseSource]

    var mapWaypoints: [CourseWaypoint] {
        var seenIDs: Set<String> = []
        return ([startPoint] + waypoints + [endPoint].compactMap { $0 })
            .filter { waypoint in
                seenIDs.insert(waypoint.id).inserted
            }
    }
}

struct CourseElevationPoint: Codable, Equatable {
    let distanceKm: Double
    let elevationMeters: Int
}

struct CourseWaypoint: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let coordinate: Coordinate
}

enum CourseDifficulty: String, Codable, Equatable {
    case easy
    case moderate
    case hard
    case veryHard

    var displayTitle: String {
        switch self {
        case .easy: "쉬움"
        case .moderate: "보통"
        case .hard: "어려움"
        case .veryHard: "매우 어려움"
        }
    }
}

enum CourseSourceQuality: String, Codable, Equatable {
    case officialTrack
    case official
    case officialMapBased
    case crossChecked

    var displayTitle: String {
        switch self {
        case .officialTrack: "공식 경로"
        case .official: "공식 코스"
        case .officialMapBased: "공식 지도 기반"
        case .crossChecked: "교차검증 코스"
        }
    }
}

struct MountainCourseSource: Identifiable, Codable, Equatable {
    let title: String
    let url: URL

    var id: String {
        url.absoluteString
    }
}

struct ChallengeSummary: Equatable {
    let blackYakProgress: ProgressMetric
    let nationalParkProgress: ProgressMetric
    let stampProgress: ProgressMetric
    let activeChallenges: [PersonalChallenge]

    static let empty = ChallengeSummary(
        blackYakProgress: ProgressMetric(completedCount: 0, totalCount: 0),
        nationalParkProgress: ProgressMetric(completedCount: 0, totalCount: 0),
        stampProgress: ProgressMetric(completedCount: 0, totalCount: 0),
        activeChallenges: []
    )
}

struct ProgressMetric: Equatable {
    let completedCount: Int
    let totalCount: Int

    var ratio: Double {
        guard totalCount > 0 else {
            return 0
        }
        return min(Double(completedCount) / Double(totalCount), 1)
    }

    var displayText: String {
        "\(completedCount)/\(totalCount)"
    }
}

struct PersonalChallenge: Identifiable, Equatable {
    let id: String
    let title: String
    let description: String
    let iconName: String
    let progress: ProgressMetric
}

struct NationalParkCodexEntry: Identifiable, Equatable {
    var id: String { mountain.id }

    let mountain: Mountain
    let parkName: String
    let shortNote: String
    let isUnlocked: Bool
}

struct CharacterStamp: Identifiable, Equatable {
    var id: String { mountain.id }

    let mountain: Mountain
    let displayName: String
    let isCollected: Bool
}
