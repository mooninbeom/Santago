import SwiftUI

enum MountainGuidePanelContext: Equatable {
    case album
    case guide

    var eyebrow: String {
        switch self {
        case .album: "산 이야기"
        case .guide: "산 정보"
        }
    }

    var subtitle: String {
        switch self {
        case .album: "산의 위치와 이름 이야기를 짧게 정리했어요"
        case .guide: "날씨, 입산 안내, 교통/주차를 산별로 정리했어요"
        }
    }

    func title(for mountain: Mountain) -> String {
        switch self {
        case .album: "\(mountain.name) 소개"
        case .guide: "산행 전 정보"
        }
    }
}

extension MountainGuide {
    var elevationDisplayText: String {
        guard let peakName = mountain.certificationPeakName, !peakName.isEmpty else {
            return "\(profile.elevationMeters)m"
        }

        return "\(profile.elevationMeters)m (\(peakName))"
    }

    var featurePointDisplayText: String {
        profile.featurePoint
    }

    var courseSummaryText: String {
        if courses.isEmpty {
            return "코스 준비 중"
        }

        return "\(courses.count)개 코스"
    }

    var courseSourceSummaryText: String {
        guard !courses.isEmpty else {
            return "검증된 코스 데이터 준비 중"
        }

        let qualities = Set(courses.map(\.sourceQuality.displayTitle))
            .sorted()
            .joined(separator: " · ")
        return "\(courses.count)개 코스 · \(qualities)"
    }
}
