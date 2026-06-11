import Foundation
import ImageIO
import UIKit
import Vision

struct MetadataOnlyRepresentativePhotoSelector: RepresentativePhotoSelecting {
    func refineCoverPhotos(for records: [HikeRecord]) async -> [HikeRecord] {
        records
    }
}

struct OnDeviceRepresentativePhotoSelector: RepresentativePhotoSelecting {
    let photoService: PhotoLibraryServicing
    let coreMLSceneAnalyzer: CoreMLPhotoSceneAnalyzing
    var maxAnalyzedPhotosPerRecord = 64

    init(
        photoService: PhotoLibraryServicing,
        coreMLSceneAnalyzer: CoreMLPhotoSceneAnalyzing = CoreMLPhotoSceneAnalyzer.shared,
        maxAnalyzedPhotosPerRecord: Int = 64
    ) {
        self.photoService = photoService
        self.coreMLSceneAnalyzer = coreMLSceneAnalyzer
        self.maxAnalyzedPhotosPerRecord = maxAnalyzedPhotosPerRecord
    }

    func refineCoverPhotos(for records: [HikeRecord]) async -> [HikeRecord] {
        var refinedRecords: [HikeRecord] = []
        refinedRecords.reserveCapacity(records.count)

        for record in records {
            if let refinedRecord = await refineCoverPhoto(for: record) {
                refinedRecords.append(refinedRecord)
            }
        }

        return refinedRecords
    }

    private func refineCoverPhoto(for record: HikeRecord) async -> HikeRecord? {
        let samples = RepresentativePhotoSampler.samples(
            from: record.photoLocalIdentifiers,
            limit: maxAnalyzedPhotosPerRecord
        )
        guard !samples.isEmpty else {
            return record
        }

        var candidates: [RepresentativePhotoCandidate] = []
        candidates.reserveCapacity(samples.count)

        for sample in samples {
            guard let image = await photoService.requestImage(
                for: sample.id,
                targetSize: CGSize(width: 720, height: 720)
            ) else {
                continue
            }

            let analysis = analyze(image: image, mountain: record.mountain)
            candidates.append(RepresentativePhotoCandidate(
                id: sample.id,
                index: sample.index,
                analysis: analysis
            ))
        }

        guard RepresentativePhotoAlbumFilter.shouldKeep(record: record, candidates: candidates) else {
            return nil
        }

        let selectedCoverID = RepresentativePhotoRanker.selectedCoverID(
            from: candidates,
            fallbackID: record.photoLocalIdentifiers.first
        ) ?? record.coverPhotoID

        return record.replacingCoverPhotoID(selectedCoverID)
    }

    private func analyze(image: UIImage, mountain: Mountain) -> RepresentativePhotoAnalysis {
        guard let cgImage = image.cgImage else {
            return .empty
        }

        let humanRequest = VNDetectHumanRectanglesRequest()
        humanRequest.upperBodyOnly = false

        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            orientation: image.imageOrientation.cgImagePropertyOrientation,
            options: [:]
        )

        do {
            try handler.perform([humanRequest])
        } catch {
            return .empty
        }

        let recognizedText = Self.recognizeText(
            in: cgImage,
            orientation: image.imageOrientation.cgImagePropertyOrientation,
            mountain: mountain
        )
        let textSignals = SummitMarkerTextMatcher.matchScore(in: recognizedText, mountain: mountain)
        let hasPerson = !(humanRequest.results ?? []).isEmpty
        let outdoorSignals = OutdoorSceneAnalyzer.analyze(image: image)
        let visualSignals = SummitMarkerVisualAnalyzer.analyze(image: image)
        let coreMLPrediction = coreMLSceneAnalyzer.predict(image: image)
        let hasVisualSummitMarker = visualSignals.summitMarkerVisualScore >= 4
            && outdoorSignals.outdoorScore >= 3
        let hasCoreMLSummitMarker = coreMLPrediction.summitMarkerConfidence >= 0.78

        return RepresentativePhotoAnalysis(
            hasSummitMarker: textSignals.hasSummitMarker || hasVisualSummitMarker || hasCoreMLSummitMarker,
            hasPerson: hasPerson,
            textScore: textSignals.score,
            hasHikingContext: textSignals.hasHikingContext || coreMLPrediction.hikingContextConfidence >= 0.55,
            outdoorScore: outdoorSignals.outdoorScore,
            summitMarkerVisualScore: visualSignals.summitMarkerVisualScore,
            coreMLSummitMarkerConfidence: coreMLPrediction.summitMarkerConfidence,
            coreMLHikingContextConfidence: coreMLPrediction.hikingContextConfidence,
            coreMLNonHikingConfidence: coreMLPrediction.nonHikingConfidence
        )
    }

    private static func recognizeText(
        in cgImage: CGImage,
        orientation: CGImagePropertyOrientation,
        mountain: Mountain
    ) -> String {
        let regions = [
            CGRect(x: 0, y: 0, width: 1, height: 1),
            CGRect(x: 0, y: 0, width: 1, height: 0.64),
            CGRect(x: 0.12, y: 0.08, width: 0.76, height: 0.70)
        ]

        var recognizedTexts: [String] = []
        var seenTexts = Set<String>()

        for region in regions {
            let textRequest = VNRecognizeTextRequest()
            textRequest.recognitionLevel = .accurate
            textRequest.usesLanguageCorrection = true
            textRequest.recognitionLanguages = ["ko-KR", "en-US"]
            textRequest.minimumTextHeight = 0.012
            textRequest.regionOfInterest = region
            textRequest.customWords = SummitMarkerTextMatcher.customWords(for: mountain)

            let handler = VNImageRequestHandler(
                cgImage: cgImage,
                orientation: orientation,
                options: [:]
            )

            do {
                try handler.perform([textRequest])
            } catch {
                continue
            }

            for observation in textRequest.results ?? [] {
                guard let text = observation.topCandidates(3)
                    .first(where: { $0.confidence >= 0.20 })?.string else {
                    continue
                }

                let normalizedText = SummitMarkerTextMatcher.normalized(text)
                guard !normalizedText.isEmpty,
                      seenTexts.insert(normalizedText).inserted else {
                    continue
                }

                recognizedTexts.append(text)
            }
        }

        return recognizedTexts.joined(separator: " ")
    }
}

enum RepresentativePhotoAlbumFilter {
    static func shouldKeep(record: HikeRecord, candidates: [RepresentativePhotoCandidate]) -> Bool {
        guard !candidates.isEmpty else {
            return true
        }

        if candidates.contains(where: { $0.analysis.hasSummitMarker }) {
            return true
        }

        if record.photoCount <= 1 {
            return false
        }

        if record.photoCount >= 4 {
            return true
        }

        let duration = record.endDate.timeIntervalSince(record.startDate)
        let outdoorEvidenceCount = candidates.filter {
            $0.analysis.outdoorScore >= 3
                || $0.analysis.coreMLHikingContextConfidence >= 0.55
                || $0.analysis.coreMLSummitMarkerConfidence >= 0.45
        }.count
        let hasHikingContext = candidates.contains {
            $0.analysis.hasHikingContext || $0.analysis.hasPerson
        }
        let looksNonHiking = candidates.allSatisfy {
            $0.analysis.coreMLNonHikingConfidence >= 0.72
                && $0.analysis.coreMLSummitMarkerConfidence < 0.35
                && $0.analysis.coreMLHikingContextConfidence < 0.45
        }

        if looksNonHiking {
            return false
        }

        if record.photoCount == 2 {
            return (duration >= 90 * 60 && outdoorEvidenceCount >= 2)
                || (duration >= 45 * 60 && outdoorEvidenceCount >= 1 && hasHikingContext)
        }

        return (duration >= 60 * 60 && outdoorEvidenceCount >= 2)
            || (duration >= 30 * 60 && outdoorEvidenceCount >= 2 && hasHikingContext)
    }
}

struct RepresentativePhotoSample: Equatable {
    let id: String
    let index: Int
}

enum RepresentativePhotoSampler {
    static func samples(from identifiers: [String], limit: Int) -> [RepresentativePhotoSample] {
        guard limit > 0 else {
            return []
        }

        guard identifiers.count > limit else {
            return identifiers.enumerated().map { index, id in
                RepresentativePhotoSample(id: id, index: index)
            }
        }

        let lastIndex = identifiers.count - 1
        let step = Double(lastIndex) / Double(limit - 1)
        var seenIndices = Set<Int>()
        var samples: [RepresentativePhotoSample] = []
        samples.reserveCapacity(limit)

        for sampleIndex in 0..<limit {
            let index = min(lastIndex, Int((Double(sampleIndex) * step).rounded()))
            guard seenIndices.insert(index).inserted else {
                continue
            }

            samples.append(RepresentativePhotoSample(id: identifiers[index], index: index))
        }

        return samples.sorted { $0.index < $1.index }
    }
}

struct RepresentativePhotoAnalysis: Equatable {
    let hasSummitMarker: Bool
    let hasPerson: Bool
    let hasHikingContext: Bool
    let textScore: Int
    let outdoorScore: Int
    let summitMarkerVisualScore: Int
    let coreMLSummitMarkerConfidence: Double
    let coreMLHikingContextConfidence: Double
    let coreMLNonHikingConfidence: Double

    init(
        hasSummitMarker: Bool,
        hasPerson: Bool,
        textScore: Int,
        hasHikingContext: Bool = false,
        outdoorScore: Int = 0,
        summitMarkerVisualScore: Int = 0,
        coreMLSummitMarkerConfidence: Double = 0,
        coreMLHikingContextConfidence: Double = 0,
        coreMLNonHikingConfidence: Double = 0
    ) {
        self.hasSummitMarker = hasSummitMarker
        self.hasPerson = hasPerson
        self.hasHikingContext = hasHikingContext
        self.textScore = textScore
        self.outdoorScore = outdoorScore
        self.summitMarkerVisualScore = summitMarkerVisualScore
        self.coreMLSummitMarkerConfidence = coreMLSummitMarkerConfidence
        self.coreMLHikingContextConfidence = coreMLHikingContextConfidence
        self.coreMLNonHikingConfidence = coreMLNonHikingConfidence
    }

    static let empty = RepresentativePhotoAnalysis(
        hasSummitMarker: false,
        hasPerson: false,
        textScore: 0,
        hasHikingContext: false,
        outdoorScore: 0,
        summitMarkerVisualScore: 0,
        coreMLSummitMarkerConfidence: 0,
        coreMLHikingContextConfidence: 0,
        coreMLNonHikingConfidence: 0
    )
}

struct RepresentativePhotoCandidate: Equatable {
    let id: String
    let index: Int
    let analysis: RepresentativePhotoAnalysis

    var priority: Int {
        var score = 0

        if analysis.hasSummitMarker {
            score += 1_200
        }

        score += analysis.textScore * 120
        score += analysis.outdoorScore * 12
        score += analysis.summitMarkerVisualScore * 160
        score += Int((analysis.coreMLSummitMarkerConfidence * 1_800).rounded())
        score += Int((analysis.coreMLHikingContextConfidence * 160).rounded())
        score -= Int((analysis.coreMLNonHikingConfidence * 520).rounded())

        if analysis.hasHikingContext {
            score += 120
        }

        if analysis.hasPerson {
            score += analysis.hasSummitMarker ? 40 : 80
        }

        return score
    }
}

enum RepresentativePhotoRanker {
    static func selectedCoverID(
        from candidates: [RepresentativePhotoCandidate],
        fallbackID: String?
    ) -> String? {
        guard !candidates.isEmpty else {
            return fallbackID
        }

        let rankedCandidates = candidates.sorted { lhs, rhs in
            if lhs.priority != rhs.priority {
                return lhs.priority > rhs.priority
            }

            if lhs.analysis.textScore != rhs.analysis.textScore {
                return lhs.analysis.textScore > rhs.analysis.textScore
            }

            return lhs.index < rhs.index
        }

        guard let bestCandidate = rankedCandidates.first else {
            return fallbackID
        }

        if bestCandidate.priority > 0 {
            return bestCandidate.id
        }

        return candidates.sorted { $0.index < $1.index }.first?.id ?? fallbackID
    }
}

private enum SummitMarkerTextMatcher {
    struct MatchResult: Equatable {
        let hasSummitMarker: Bool
        let hasHikingContext: Bool
        let score: Int
    }

    static func matchScore(in recognizedText: String, mountain: Mountain) -> MatchResult {
        let normalizedText = normalized(recognizedText)
        guard !normalizedText.isEmpty else {
            return MatchResult(hasSummitMarker: false, hasHikingContext: false, score: 0)
        }

        var score = 0
        let mountainTokens = tokens(from: mountain.name)
        if mountainTokens.contains(where: normalizedText.contains) {
            score += 5
        }

        let peakTokens = mountain.certificationPeakName
            .map(tokens(from:)) ?? []
        let specificPeakTokens = peakTokens.filter { !genericSummitTokens.contains($0) }
        if specificPeakTokens.contains(where: normalizedText.contains) {
            score += 3
        }

        if summitContextTokens.contains(where: normalizedText.contains) {
            score += 1
        }

        if elevationTokens.contains(where: normalizedText.contains) {
            score += 1
        }

        if certificationTokens.contains(where: normalizedText.contains) {
            score += 2
        }

        let hasHikingContext = hikingContextTokens.contains(where: normalizedText.contains)
        let hasSummitMarker = score >= 3
            || (score >= 2 && hasHikingContext)

        return MatchResult(
            hasSummitMarker: hasSummitMarker,
            hasHikingContext: hasHikingContext,
            score: score
        )
    }

    static func customWords(for mountain: Mountain) -> [String] {
        var words = [
            mountain.name,
            mountain.name.replacingOccurrences(of: "산", with: ""),
            "정상",
            "정상석",
            "해발",
            "블랙야크",
            "명산100",
            "국립공원",
            "탐방로"
        ]

        if let peakName = mountain.certificationPeakName {
            words.append(peakName)
        }

        if let nationalParkName = mountain.nationalParkName {
            words.append(nationalParkName)
        }

        return Array(Set(words.filter { !$0.isEmpty }))
    }

    private static let genericSummitTokens: Set<String> = [
        "정상",
        "정상석",
        "봉",
        "1봉",
        "2봉",
        "통제시"
    ]

    private static let summitContextTokens = [
        "정상",
        "정상석",
        "해발",
        "백록담",
        "대청봉",
        "비로봉",
        "천왕봉",
        "향적봉",
        "고당봉",
        "천황봉"
    ]

    private static let elevationTokens = [
        "해발",
        "고도",
        "m",
        "meter",
        "metre"
    ]

    private static let certificationTokens = [
        "블랙야크",
        "명산100",
        "bac",
        "인증",
        "정복",
        "등정"
    ]

    private static let hikingContextTokens = [
        "정상",
        "정상석",
        "탐방로",
        "등산",
        "산행",
        "쉼터",
        "대피소",
        "국립공원",
        "해발",
        "고도",
        "봉",
        "령",
        "재"
    ]

    private static func tokens(from text: String) -> [String] {
        let parenthesisRemoved = text.replacingOccurrences(
            of: "\\([^)]*\\)",
            with: " ",
            options: .regularExpression
        )
        let splitTokens = parenthesisRemoved
            .components(separatedBy: CharacterSet(charactersIn: "/,· "))
            .map(normalized)
            .filter { !$0.isEmpty }

        return Array(Set(([normalized(text), normalized(parenthesisRemoved)] + splitTokens)
            .filter { $0.count >= 2 }))
    }

    static func normalized(_ text: String) -> String {
        text
            .folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "ko_KR"))
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
    }
}

private struct OutdoorSceneSignals: Equatable {
    let outdoorScore: Int
}

private struct SummitMarkerVisualSignals: Equatable {
    let summitMarkerVisualScore: Int
}

private enum SummitMarkerVisualAnalyzer {
    static func analyze(image: UIImage) -> SummitMarkerVisualSignals {
        guard let cgImage = image.cgImage else {
            return SummitMarkerVisualSignals(summitMarkerVisualScore: 0)
        }

        let width = 44
        let height = 44
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return SummitMarkerVisualSignals(summitMarkerVisualScore: 0)
        }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        let minX = Int(Double(width) * 0.20)
        let maxX = Int(Double(width) * 0.82)
        let minY = Int(Double(height) * 0.32)
        let maxY = Int(Double(height) * 0.78)
        var stoneMask = [Bool](repeating: false, count: width * height)
        var darkMask = [Bool](repeating: false, count: width * height)

        for y in minY..<maxY {
            for x in minX..<maxX {
                let index = (y * width + x) * 4
                let red = Double(pixels[index]) / 255
                let green = Double(pixels[index + 1]) / 255
                let blue = Double(pixels[index + 2]) / 255
                let brightness = (red + green + blue) / 3
                let maxChannel = max(red, green, blue)
                let minChannel = min(red, green, blue)
                let saturation = maxChannel == 0 ? 0 : (maxChannel - minChannel) / maxChannel
                let isNeutralStone = saturation <= 0.24 && brightness >= 0.28 && brightness <= 0.88
                let isWarmStone = red >= green * 0.92
                    && green >= blue * 0.78
                    && saturation <= 0.36
                    && brightness >= 0.34
                    && brightness <= 0.90

                stoneMask[y * width + x] = isNeutralStone || isWarmStone
                darkMask[y * width + x] = brightness <= 0.34 && saturation <= 0.42
            }
        }

        let visualScore = bestComponentScore(
            in: stoneMask,
            darkMask: darkMask,
            width: width,
            height: height,
            minX: minX,
            maxX: maxX,
            minY: minY,
            maxY: maxY
        )

        return SummitMarkerVisualSignals(summitMarkerVisualScore: visualScore)
    }

    private static func bestComponentScore(
        in mask: [Bool],
        darkMask: [Bool],
        width: Int,
        height: Int,
        minX: Int,
        maxX: Int,
        minY: Int,
        maxY: Int
    ) -> Int {
        var visited = [Bool](repeating: false, count: width * height)
        var bestScore = 0

        for y in minY..<maxY {
            for x in minX..<maxX {
                let startIndex = y * width + x
                guard mask[startIndex], !visited[startIndex] else {
                    continue
                }

                var queue = [(x: x, y: y)]
                var head = 0
                var component = (count: 0, minX: x, maxX: x, minY: y, maxY: y)
                visited[startIndex] = true

                while head < queue.count {
                    let point = queue[head]
                    head += 1
                    component.count += 1
                    component.minX = min(component.minX, point.x)
                    component.maxX = max(component.maxX, point.x)
                    component.minY = min(component.minY, point.y)
                    component.maxY = max(component.maxY, point.y)

                    for neighbor in neighbors(of: point, width: width, height: height) {
                        guard neighbor.x >= minX,
                              neighbor.x < maxX,
                              neighbor.y >= minY,
                              neighbor.y < maxY else {
                            continue
                        }

                        let neighborIndex = neighbor.y * width + neighbor.x
                        guard mask[neighborIndex], !visited[neighborIndex] else {
                            continue
                        }

                        visited[neighborIndex] = true
                        queue.append(neighbor)
                    }
                }

                bestScore = max(
                    bestScore,
                    componentScore(
                        component,
                        darkMask: darkMask,
                        width: width,
                        height: height,
                        searchArea: (width: maxX - minX, height: maxY - minY)
                    )
                )
            }
        }

        return bestScore
    }

    private static func componentScore(
        _ component: (count: Int, minX: Int, maxX: Int, minY: Int, maxY: Int),
        darkMask: [Bool],
        width: Int,
        height: Int,
        searchArea: (width: Int, height: Int)
    ) -> Int {
        guard component.count >= 8 else {
            return 0
        }

        let componentWidth = component.maxX - component.minX + 1
        let componentHeight = component.maxY - component.minY + 1
        let aspectRatio = Double(componentWidth) / Double(max(componentHeight, 1))
        let areaRatio = Double(component.count) / Double(searchArea.width * searchArea.height)

        guard areaRatio <= 0.28, (0.45...2.60).contains(aspectRatio) else {
            return 0
        }

        let darkPixelCount = darkPixelCount(
            near: component,
            in: darkMask,
            width: width,
            height: height
        )

        var score = 1
        if areaRatio >= 0.012 { score += 1 }
        if areaRatio >= 0.026 { score += 1 }
        if areaRatio >= 0.050 { score += 1 }
        if darkPixelCount >= 2 { score += 1 }

        return min(score, 5)
    }

    private static func darkPixelCount(
        near component: (count: Int, minX: Int, maxX: Int, minY: Int, maxY: Int),
        in mask: [Bool],
        width: Int,
        height: Int
    ) -> Int {
        let minX = max(component.minX - 1, 0)
        let maxX = min(component.maxX + 1, width - 1)
        let minY = max(component.minY - 1, 0)
        let maxY = min(component.maxY + 1, height - 1)
        var count = 0

        for y in minY...maxY {
            for x in minX...maxX where mask[y * width + x] {
                count += 1
            }
        }

        return count
    }

    private static func neighbors(
        of point: (x: Int, y: Int),
        width: Int,
        height: Int
    ) -> [(x: Int, y: Int)] {
        [
            (x: max(point.x - 1, 0), y: point.y),
            (x: min(point.x + 1, width - 1), y: point.y),
            (x: point.x, y: max(point.y - 1, 0)),
            (x: point.x, y: min(point.y + 1, height - 1))
        ]
    }
}

private enum OutdoorSceneAnalyzer {
    static func analyze(image: UIImage) -> OutdoorSceneSignals {
        guard let cgImage = image.cgImage else {
            return OutdoorSceneSignals(outdoorScore: 0)
        }

        let width = 28
        let height = 28
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return OutdoorSceneSignals(outdoorScore: 0)
        }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var greenCount = 0
        var skyCount = 0
        var darkNaturalCount = 0
        let totalCount = width * height

        for index in stride(from: 0, to: pixels.count, by: 4) {
            let red = Double(pixels[index]) / 255
            let green = Double(pixels[index + 1]) / 255
            let blue = Double(pixels[index + 2]) / 255
            let brightness = (red + green + blue) / 3

            if green > red * 1.06, green > blue * 0.92, green > 0.20 {
                greenCount += 1
            }

            if blue > red * 1.05, blue >= green * 0.88, brightness > 0.42 {
                skyCount += 1
            }

            if green >= red * 0.86, green >= blue * 0.72, brightness < 0.42 {
                darkNaturalCount += 1
            }
        }

        let greenRatio = Double(greenCount) / Double(totalCount)
        let skyRatio = Double(skyCount) / Double(totalCount)
        let darkRatio = Double(darkNaturalCount) / Double(totalCount)

        var score = 0
        if greenRatio >= 0.14 { score += 2 }
        if skyRatio >= 0.12 { score += 2 }
        if darkRatio >= 0.16 { score += 1 }

        return OutdoorSceneSignals(outdoorScore: score)
    }
}

private extension HikeRecord {
    func replacingCoverPhotoID(_ coverPhotoID: String) -> HikeRecord {
        HikeRecord(
            id: id,
            mountain: mountain,
            startDate: startDate,
            endDate: endDate,
            photoLocalIdentifiers: photoLocalIdentifiers,
            coverPhotoID: coverPhotoID,
            characterAssetName: characterAssetName
        )
    }
}

private extension UIImage.Orientation {
    var cgImagePropertyOrientation: CGImagePropertyOrientation {
        switch self {
        case .up:
            return .up
        case .upMirrored:
            return .upMirrored
        case .down:
            return .down
        case .downMirrored:
            return .downMirrored
        case .left:
            return .left
        case .leftMirrored:
            return .leftMirrored
        case .right:
            return .right
        case .rightMirrored:
            return .rightMirrored
        @unknown default:
            return .up
        }
    }
}
