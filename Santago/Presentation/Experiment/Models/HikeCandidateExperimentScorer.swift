import CoreLocation
import Foundation

struct HikeCandidateExperimentResult {
    let totalPhotoCount: Int
    let matchedPhotoCount: Int
    let generatedRecordCount: Int
    let analyzedAt: Date
    let candidates: [HikeCandidateExperimentItem]

    var needsReviewCount: Int {
        candidates.filter { $0.decision == .needsReview }.count
    }
}

struct HikeCandidateExperimentItem: Identifiable, Hashable {
    let id: UUID
    let record: HikeRecord
    let score: Int
    let decision: HikeCandidateExperimentDecision
    let reasons: [String]
    let isUrbanSensitive: Bool
    let durationMinutes: Int
    let movementMeters: CLLocationDistance
    let minSummitDistanceMeters: CLLocationDistance?
    let photos: [PhotoMetadata]

    var primaryReason: String {
        reasons.first ?? "위치와 시간 기준으로 후보로 분류했어요."
    }

    var durationText: String {
        if durationMinutes >= 60 {
            return "\(durationMinutes / 60)시간 \(durationMinutes % 60)분"
        }

        return "\(durationMinutes)분"
    }

    var movementText: String {
        guard movementMeters > 0 else {
            return "이동 적음"
        }

        if movementMeters >= 1_000 {
            return String(format: "%.1fkm 이동", movementMeters / 1_000)
        }

        return "\(Int(movementMeters.rounded()))m 이동"
    }
}

enum HikeCandidateExperimentDecision: Hashable {
    case autoReady
    case needsReview
    case lowConfidence

    var title: String {
        switch self {
        case .autoReady:
            return "자동 가능"
        case .needsReview:
            return "확인 필요"
        case .lowConfidence:
            return "낮은 신뢰"
        }
    }

    var detail: String {
        switch self {
        case .autoReady:
            return "산행으로 볼 근거가 충분해요. 실험 탭에서만 앨범으로 추가할 수 있어요."
        case .needsReview:
            return "산 근처 사진이지만 생활권 사진일 수도 있어요. 앨범에 넣을 사진을 골라주세요."
        case .lowConfidence:
            return "산행 근거가 약해요. 반복 오탐이면 위치 제외를 테스트해보세요."
        }
    }
}

enum HikeCandidateExperimentScorer {
    private struct Evidence {
        let coordinateCount: Int
        let coordinateCoverage: Double
        let durationMinutes: Int
        let movementMeters: CLLocationDistance
        let routeMovementMeters: CLLocationDistance
        let medianNearestNeighborMeters: CLLocationDistance
        let maxSequentialJumpMeters: CLLocationDistance
        let medianSequentialStepMeters: CLLocationDistance
        let minSummitDistanceMeters: CLLocationDistance?

        var hasReliableLocation: Bool {
            coordinateCount >= 2 && coordinateCoverage >= 0.7
        }

        var hasHikeDuration: Bool {
            (75...720).contains(durationMinutes)
        }

        var hasAutoReadyDuration: Bool {
            (100...720).contains(durationMinutes)
        }

        var hasMeaningfulMovement: Bool {
            movementMeters >= 550 || routeMovementMeters >= 900
        }

        var hasStrongMovement: Bool {
            movementMeters >= 1_600 || routeMovementMeters >= 1_600
        }

        var hasStrongSummitProximity: Bool {
            guard let minSummitDistanceMeters else {
                return false
            }

            return minSummitDistanceMeters <= 2_200
        }

        var hasPeakProximity: Bool {
            guard let minSummitDistanceMeters else {
                return false
            }

            return minSummitDistanceMeters <= 800
        }

        var hasAutoReadyMountainProximity: Bool {
            guard let minSummitDistanceMeters else {
                return false
            }

            return minSummitDistanceMeters <= 4_000
        }

        var hasAutoReadyActivityProfile: Bool {
            hasStrongMovement || (durationMinutes >= 120 && movementMeters >= 900)
        }

        var hasLocalGPSDrift: Bool {
            routeMovementMeters >= 900
                && movementMeters < 550
                && medianNearestNeighborMeters < 160
                && medianSequentialStepMeters < 250
        }

        var hasClusteredLongJump: Bool {
            movementMeters >= 1_600
                && medianNearestNeighborMeters < 120
                && maxSequentialJumpMeters > max(1_200, medianSequentialStepMeters * 8)
        }

        var hasStrongPeakHikeEvidence: Bool {
            coordinateCount >= 40
                && coordinateCoverage >= 0.9
                && durationMinutes >= 120
                && max(movementMeters, routeMovementMeters) >= 6_000
                && hasPeakProximity
        }

        var hasReviewBlockingClusteredLongJump: Bool {
            hasClusteredLongJump && !hasStrongPeakHikeEvidence
        }

        var isTooFastForTypicalHike: Bool {
            guard durationMinutes > 0 else {
                return false
            }

            return max(movementMeters, routeMovementMeters) / Double(durationMinutes) > 100
        }

        var isStationaryNearMountain: Bool {
            guard coordinateCount >= 2 else {
                return false
            }

            return movementMeters < 220
        }

        var isVeryShortStop: Bool {
            durationMinutes < 18
        }

        var isOverlongWindow: Bool {
            durationMinutes > 16 * 60
        }
    }

    private static let highRiskMountainIDs: Set<String> = [
        "geumjeongsan",
        "gwanaksan",
        "bukhansan",
        "cheonggyesan",
        "suraksan",
        "manisan",
        "dobongsan",
        "biseulsan",
        "mudeungsan",
        "gyeryongsan",
        "palgongsan",
        "namsan-gyeongju"
    ]

    private struct MovementProfile {
        let estimatedMovementMeters: CLLocationDistance
        let routeMovementMeters: CLLocationDistance
        let medianNearestNeighborMeters: CLLocationDistance
        let maxSequentialJumpMeters: CLLocationDistance
        let medianSequentialStepMeters: CLLocationDistance
    }

    static func score(records: [HikeRecord], photos: [PhotoMetadata]) -> [HikeCandidateExperimentItem] {
        let photosByID = Dictionary(uniqueKeysWithValues: photos.map { ($0.id, $0) })

        return records
            .map { record in
                let recordPhotos = record.photoLocalIdentifiers.compactMap { photosByID[$0] }
                return score(record: record, photos: recordPhotos)
            }
            .sorted {
                if $0.decision != $1.decision {
                    return $0.decision.sortPriority < $1.decision.sortPriority
                }

                if $0.score != $1.score {
                    return $0.score > $1.score
                }

                return $0.record.startDate > $1.record.startDate
            }
    }

    private static func score(record: HikeRecord, photos: [PhotoMetadata]) -> HikeCandidateExperimentItem {
        let coordinates = photos.compactMap(\.coordinate)
        let durationMinutes = max(0, Int(record.endDate.timeIntervalSince(record.startDate) / 60))
        let movementProfile = movementProfile(from: coordinates)
        let movementMeters = movementProfile.estimatedMovementMeters
        let minSummitDistanceMeters = coordinates
            .map { $0.location.distance(from: record.mountain.coordinate.location) }
            .min()
        let isUrbanSensitive = isUrbanSensitiveMountain(record.mountain)
        let evidence = Evidence(
            coordinateCount: coordinates.count,
            coordinateCoverage: record.photoCount == 0 ? 0 : Double(coordinates.count) / Double(record.photoCount),
            durationMinutes: durationMinutes,
            movementMeters: movementMeters,
            routeMovementMeters: movementProfile.routeMovementMeters,
            medianNearestNeighborMeters: movementProfile.medianNearestNeighborMeters,
            maxSequentialJumpMeters: movementProfile.maxSequentialJumpMeters,
            medianSequentialStepMeters: movementProfile.medianSequentialStepMeters,
            minSummitDistanceMeters: minSummitDistanceMeters
        )

        var score = 0
        var reasons: [String] = []

        if record.photoCount >= 20 {
            score += 20
            reasons.append("사진이 \(record.photoCount)장이라 하나의 산행 흐름으로 보기 좋아요.")
        } else if record.photoCount >= 10 {
            score += 17
            reasons.append("사진이 \(record.photoCount)장이라 산행 묶음 가능성이 높아요.")
        } else if record.photoCount >= 5 {
            score += 12
            reasons.append("사진 \(record.photoCount)장이 같은 산 근처에서 발견됐어요.")
        } else if record.photoCount >= 3 {
            score += 6
            reasons.append("사진 수가 적어 산행 여부 확인이 필요해요.")
        } else {
            score -= 8
            reasons.append("사진 수가 적어 자동 생성에는 부족해요.")
        }

        if durationMinutes >= 180 && durationMinutes <= 600 {
            score += 22
            reasons.append("촬영 시간이 \(durationText(durationMinutes)) 이어져 산행 흐름과 잘 맞아요.")
        } else if durationMinutes >= 75 && durationMinutes <= 720 {
            score += 17
            reasons.append("촬영 시간이 \(durationText(durationMinutes)) 이어졌어요.")
        } else if durationMinutes >= 35 {
            score += 9
            reasons.append("촬영 시간이 \(durationMinutes)분 이어졌어요.")
        } else if durationMinutes >= 18 {
            score += 3
            reasons.append("촬영 시간이 짧아 산행 여부 확인이 필요해요.")
        } else {
            score -= 12
            reasons.append("짧은 방문처럼 보여 자동 생성에는 부족해요.")
        }

        if evidence.isOverlongWindow {
            score -= 12
            reasons.append("촬영 간격이 길어 하루 산행으로 보기 어려워요.")
        }

        let effectiveMovementMeters = max(movementMeters, movementProfile.routeMovementMeters)

        if evidence.hasLocalGPSDrift {
            score -= isUrbanSensitive ? 24 : 16
            reasons.append("사진 위치가 작은 범위 안에서 흔들려 GPS 오차일 수 있어요.")
        } else if movementMeters >= 4_000 || movementProfile.routeMovementMeters >= 4_000 {
            score += 24
            reasons.append("사진 위치가 \(formattedDistance(effectiveMovementMeters)) 이동해 산행 동선이 뚜렷해요.")
        } else if movementMeters >= 1_600 || movementProfile.routeMovementMeters >= 1_600 {
            score += 19
            reasons.append("사진 위치가 \(formattedDistance(effectiveMovementMeters)) 정도 이동했어요.")
        } else if movementMeters >= 550 || movementProfile.routeMovementMeters >= 900 {
            score += 11
            reasons.append("사진 위치가 조금 이동했어요.")
        } else if evidence.isStationaryNearMountain {
            score -= isUrbanSensitive ? 24 : 16
            reasons.append("사진 위치 이동이 적어 생활권 사진일 수 있어요.")
        } else if !coordinates.isEmpty {
            score += 1
            reasons.append("사진 위치 이동 증거가 약해 확인이 필요해요.")
        }

        if evidence.isTooFastForTypicalHike {
            score -= 18
            reasons.append("촬영 시간에 비해 위치 변화가 커서 차량 이동 가능성을 확인해야 해요.")
        }

        if evidence.hasReviewBlockingClusteredLongJump {
            score -= 16
            reasons.append("사진 위치가 떨어진 두 지점에 몰려 있어 산행 동선인지 확인해야 해요.")
        }

        if let minSummitDistanceMeters {
            if minSummitDistanceMeters <= 800 {
                score += 24
                reasons.append("정상 기준점 가까운 사진이 포함됐어요.")
            } else if minSummitDistanceMeters <= 2_200 {
                score += 19
                reasons.append("산 중심부에 가까운 사진이 있어요.")
            } else if minSummitDistanceMeters <= 5_000 {
                score += 10
                reasons.append("산 중심 권역에 가까운 사진이 있어요.")
            } else if minSummitDistanceMeters <= min(record.mountain.matchingRadiusMeters, 8_000) {
                score += 3
                reasons.append("산 주변 권역 사진이 포함됐어요.")
            } else {
                score -= 6
                reasons.append("정상 기준점과 거리가 있어 확인이 필요해요.")
            }
        }

        if evidence.coordinateCoverage >= 0.9 {
            score += 6
            reasons.append("대부분의 사진에 위치 정보가 있어요.")
        } else if evidence.coordinateCoverage >= 0.7 {
            score += 3
        } else {
            score -= 10
            reasons.append("위치 정보가 부족해 자동 생성하기 어려워요.")
        }

        if isUrbanSensitive {
            score -= 8
            reasons.append("도심형 산이라 자동 생성 기준을 더 엄격하게 적용했어요.")
        }

        let clampedScore = max(0, min(100, score))
        let decision = decision(for: clampedScore, evidence: evidence, isUrbanSensitive: isUrbanSensitive)
        if reasons.isEmpty {
            reasons.append("위치 기준으로 산 근처 후보에 포함됐어요.")
        }

        return HikeCandidateExperimentItem(
            id: record.id,
            record: record,
            score: clampedScore,
            decision: decision,
            reasons: reasons,
            isUrbanSensitive: isUrbanSensitive,
            durationMinutes: durationMinutes,
            movementMeters: evidence.hasLocalGPSDrift ? movementMeters : max(movementMeters, movementProfile.routeMovementMeters),
            minSummitDistanceMeters: minSummitDistanceMeters,
            photos: photos
        )
    }

    private static func isUrbanSensitiveMountain(_ mountain: Mountain) -> Bool {
        highRiskMountainIDs.contains(mountain.id)
    }

    private static func decision(
        for score: Int,
        evidence: Evidence,
        isUrbanSensitive: Bool
    ) -> HikeCandidateExperimentDecision {
        let autoThreshold = isUrbanSensitive ? 77 : 70
        let reviewThreshold = isUrbanSensitive ? 48 : 42
        let canAutoGenerate = evidence.hasReliableLocation
            && evidence.hasAutoReadyDuration
            && !evidence.isVeryShortStop
            && !evidence.isOverlongWindow
            && evidence.hasAutoReadyMountainProximity
            && evidence.hasAutoReadyActivityProfile
            && !evidence.hasLocalGPSDrift
            && !evidence.isTooFastForTypicalHike
            && !evidence.hasReviewBlockingClusteredLongJump
        let canAutoGenerateInUrbanMountain = !isUrbanSensitive
            || evidence.hasPeakProximity
        let canSurfaceAsReviewCandidate = evidence.hasReliableLocation
            && evidence.durationMinutes >= 35
            && evidence.hasMeaningfulMovement
            && !evidence.isOverlongWindow
            && !evidence.hasLocalGPSDrift
            && !evidence.isTooFastForTypicalHike
            && !evidence.hasReviewBlockingClusteredLongJump

        if score >= autoThreshold && canAutoGenerate && canAutoGenerateInUrbanMountain {
            return .autoReady
        }

        if score >= reviewThreshold || canSurfaceAsReviewCandidate {
            return .needsReview
        }

        return .lowConfidence
    }

    private static func durationText(_ minutes: Int) -> String {
        if minutes >= 60 {
            let hours = minutes / 60
            let remainder = minutes % 60
            if remainder == 0 {
                return "\(hours)시간"
            }

            return "\(hours)시간 \(remainder)분"
        }

        return "\(minutes)분"
    }

    private static func movementProfile(from coordinates: [Coordinate]) -> MovementProfile {
        guard coordinates.count >= 2 else {
            return MovementProfile(
                estimatedMovementMeters: 0,
                routeMovementMeters: 0,
                medianNearestNeighborMeters: 0,
                maxSequentialJumpMeters: 0,
                medianSequentialStepMeters: 0
            )
        }

        let sampledCoordinates = coordinatesRemovingIsolatedOutliers(from: Array(coordinates.prefix(80)))
        var maxDistance: CLLocationDistance = 0

        for index in sampledCoordinates.indices {
            for otherIndex in sampledCoordinates.indices where otherIndex > index {
                let distance = sampledCoordinates[index].location.distance(from: sampledCoordinates[otherIndex].location)
                maxDistance = max(maxDistance, distance)
            }
        }

        let sequentialDistances = zip(sampledCoordinates, sampledCoordinates.dropFirst())
            .map { $0.location.distance(from: $1.location) }
        let nearestDistances = sampledCoordinates.indices.map { index in
            sampledCoordinates.indices
                .filter { $0 != index }
                .map { sampledCoordinates[index].location.distance(from: sampledCoordinates[$0].location) }
                .min() ?? 0
        }

        return MovementProfile(
            estimatedMovementMeters: maxDistance,
            routeMovementMeters: sequentialDistances.reduce(0, +),
            medianNearestNeighborMeters: medianDistance(nearestDistances),
            maxSequentialJumpMeters: sequentialDistances.max() ?? 0,
            medianSequentialStepMeters: medianDistance(sequentialDistances)
        )
    }

    private static func coordinatesRemovingIsolatedOutliers(from coordinates: [Coordinate]) -> [Coordinate] {
        guard coordinates.count >= 6 else {
            return coordinates
        }

        let nearestDistances = coordinates.indices.map { index in
            coordinates.indices
                .filter { $0 != index }
                .map { coordinates[index].location.distance(from: coordinates[$0].location) }
                .min() ?? 0
        }
        let sortedNearestDistances = nearestDistances.sorted()
        let medianNearestDistance = sortedNearestDistances[sortedNearestDistances.count / 2]
        let outlierThreshold = max(1_500, medianNearestDistance * 8)
        let filteredCoordinates = zip(coordinates, nearestDistances)
            .filter { $0.1 <= outlierThreshold }
            .map(\.0)
        let maximumOutlierCount = min(5, max(2, Int(ceil(Double(coordinates.count) * 0.15))))

        guard filteredCoordinates.count >= max(4, coordinates.count - maximumOutlierCount) else {
            return coordinates
        }

        return filteredCoordinates
    }

    private static func medianDistance(_ distances: [CLLocationDistance]) -> CLLocationDistance {
        guard !distances.isEmpty else {
            return 0
        }

        let sortedDistances = distances.sorted()
        return sortedDistances[sortedDistances.count / 2]
    }

    private static func formattedDistance(_ distance: CLLocationDistance) -> String {
        if distance >= 1_000 {
            return String(format: "%.1fkm", distance / 1_000)
        }

        return "\(Int(distance.rounded()))m"
    }
}

private extension HikeCandidateExperimentDecision {
    var sortPriority: Int {
        switch self {
        case .needsReview:
            return 0
        case .autoReady:
            return 1
        case .lowConfidence:
            return 2
        }
    }
}
