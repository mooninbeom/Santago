import SwiftUI

extension MountainCourse {
    var mapCoordinates: [Coordinate] {
        if routePoints.count >= 2 {
            return routePoints
        }

        return mapWaypoints.map(\.coordinate)
    }

    var distanceDisplayText: String {
        guard let distanceKm else {
            return "거리 확인 중"
        }

        return String(format: "%.1fkm", distanceKm)
    }

    var hasElevationProfile: Bool {
        elevationGainMeters != nil && (elevationProfile?.count ?? 0) >= 2
    }

    var elevationGainDisplayText: String {
        guard let elevationGainMeters else {
            return "확인 중"
        }

        return "\(elevationGainMeters.formatted())m"
    }

    var maxElevationDisplayText: String {
        guard let maxElevationMeters else {
            return "확인 중"
        }

        return "\(maxElevationMeters.formatted())m"
    }

    var durationDisplayText: String {
        guard let durationMinutes else {
            return "시간 확인 중"
        }

        let hours = durationMinutes / 60
        let minutes = durationMinutes % 60

        if hours == 0 {
            return "\(minutes)분"
        }

        if minutes == 0 {
            return "\(hours)시간"
        }

        return "\(hours)시간 \(minutes)분"
    }
}


extension CourseDifficulty {
    var tint: Color {
        switch self {
        case .easy:
            SantagoTheme.sage
        case .moderate:
            SantagoTheme.meadow
        case .hard:
            SantagoTheme.peach
        case .veryHard:
            .red.opacity(0.78)
        }
    }
}

func preferredGuides(ids: [String], guides: [MountainGuide]) -> [MountainGuide] {
    let preferred = ids.compactMap { id in
        guides.first { $0.mountain.id == id }
    }

    if preferred.count >= 5 {
        return preferred
    }

    let preferredIDs = Set(preferred.map(\.id))
    return preferred + Array(guides.filter { !preferredIDs.contains($0.id) }.prefix(6 - preferred.count))
}
