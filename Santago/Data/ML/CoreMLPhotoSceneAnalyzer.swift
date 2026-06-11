import CoreML
import Foundation
import UIKit

struct CoreMLScenePrediction: Equatable {
    let summitMarkerConfidence: Double
    let hikingContextConfidence: Double
    let nonHikingConfidence: Double
    let isModelAvailable: Bool

    static let unavailable = CoreMLScenePrediction(
        summitMarkerConfidence: 0,
        hikingContextConfidence: 0,
        nonHikingConfidence: 0,
        isModelAvailable: false
    )
}

protocol CoreMLPhotoSceneAnalyzing {
    func predict(image: UIImage) -> CoreMLScenePrediction
}

final class CoreMLPhotoSceneAnalyzer: CoreMLPhotoSceneAnalyzing {
    static let shared = CoreMLPhotoSceneAnalyzer()

    private let model: MLModel?

    init(bundle: Bundle = .main) {
        model = Self.loadModel(from: bundle)
    }

    func predict(image: UIImage) -> CoreMLScenePrediction {
        guard let model,
              let features = SantagoCoreMLSceneFeatureExtractor.features(from: image),
              let input = try? MLMultiArray(shape: [NSNumber(value: features.count)], dataType: .double) else {
            return .unavailable
        }

        for (index, feature) in features.enumerated() {
            input[index] = NSNumber(value: feature)
        }

        guard let provider = try? MLDictionaryFeatureProvider(dictionary: [
            "features": MLFeatureValue(multiArray: input)
        ]),
            let output = try? model.prediction(from: provider),
            let probabilities = output.featureValue(for: "probabilities")?.multiArrayValue,
            probabilities.count >= 3 else {
            return .unavailable
        }

        return CoreMLScenePrediction(
            summitMarkerConfidence: probabilities[0].doubleValue,
            hikingContextConfidence: probabilities[1].doubleValue,
            nonHikingConfidence: probabilities[2].doubleValue,
            isModelAvailable: true
        )
    }

    private static func loadModel(from bundle: Bundle) -> MLModel? {
        if let compiledURL = bundle.url(
            forResource: "SantagoSummitSceneClassifier",
            withExtension: "mlmodelc"
        ) {
            return try? MLModel(contentsOf: compiledURL)
        }

        guard let modelURL = bundle.url(
            forResource: "SantagoSummitSceneClassifier",
            withExtension: "mlmodel"
        ) else {
            return nil
        }

        guard let compiledURL = try? MLModel.compileModel(at: modelURL) else {
            return nil
        }

        return try? MLModel(contentsOf: compiledURL)
    }
}

enum SantagoCoreMLSceneFeatureExtractor {
    static let featureCount = 14

    static func features(from image: UIImage) -> [Double]? {
        guard let pixels = normalizedPixels(from: image, width: 44, height: 44) else {
            return nil
        }

        let width = 44
        let height = 44
        let minX = Int(Double(width) * 0.20)
        let maxX = Int(Double(width) * 0.82)
        let minY = Int(Double(height) * 0.32)
        let maxY = Int(Double(height) * 0.78)
        let roiArea = max((maxX - minX) * (maxY - minY), 1)
        let totalCount = width * height

        var greenMask = [Bool](repeating: false, count: totalCount)
        var skyMask = [Bool](repeating: false, count: totalCount)
        var darkNaturalMask = [Bool](repeating: false, count: totalCount)
        var stoneMask = [Bool](repeating: false, count: totalCount)
        var darkMask = [Bool](repeating: false, count: totalCount)

        var brightnessSum = 0.0
        var saturationSum = 0.0
        var roiStoneCount = 0
        var lowerDarkCount = 0
        var lowerCount = 0

        for y in 0..<height {
            for x in 0..<width {
                let pixelIndex = y * width + x
                let sourceIndex = pixelIndex * 4
                let red = Double(pixels[sourceIndex]) / 255
                let green = Double(pixels[sourceIndex + 1]) / 255
                let blue = Double(pixels[sourceIndex + 2]) / 255
                let brightness = (red + green + blue) / 3
                let maxChannel = max(red, green, blue)
                let minChannel = min(red, green, blue)
                let saturation = maxChannel == 0 ? 0 : (maxChannel - minChannel) / maxChannel

                brightnessSum += brightness
                saturationSum += saturation

                let isGreen = green > red * 1.06 && green > blue * 0.92 && green > 0.20
                let isSky = blue > red * 1.05 && blue >= green * 0.88 && brightness > 0.42
                let isDarkNatural = green >= red * 0.86 && green >= blue * 0.72 && brightness < 0.42
                let isNeutralStone = saturation <= 0.24 && brightness >= 0.28 && brightness <= 0.88
                let isWarmStone = red >= green * 0.92
                    && green >= blue * 0.78
                    && saturation <= 0.36
                    && brightness >= 0.34
                    && brightness <= 0.90
                let isDark = brightness <= 0.34 && saturation <= 0.42

                greenMask[pixelIndex] = isGreen
                skyMask[pixelIndex] = isSky
                darkNaturalMask[pixelIndex] = isDarkNatural
                stoneMask[pixelIndex] = isNeutralStone || isWarmStone
                darkMask[pixelIndex] = isDark

                if y >= minY, y < maxY, x >= minX, x < maxX, stoneMask[pixelIndex] {
                    roiStoneCount += 1
                }

                if y >= Int(Double(height) * 0.62) {
                    lowerCount += 1
                    if isDark {
                        lowerDarkCount += 1
                    }
                }
            }
        }

        let component = bestStoneComponent(
            stoneMask: stoneMask,
            darkMask: darkMask,
            width: width,
            height: height,
            minX: minX,
            maxX: maxX,
            minY: minY,
            maxY: maxY
        )
        let centerXScore = max(0, 1 - abs(component.centerX - 0.5) * 2)
        let centerYScore = max(0, 1 - abs(component.centerY - 0.56) / 0.30)
        let aspectScore = max(0, 1 - abs(component.aspect - 1.10) / 1.60)

        return [
            ratio(greenMask),
            ratio(skyMask),
            ratio(darkNaturalMask),
            Double(roiStoneCount) / Double(roiArea),
            component.areaRatio,
            aspectScore,
            component.fillRatio,
            centerXScore,
            centerYScore,
            component.darkRatio,
            component.score,
            brightnessSum / Double(totalCount),
            saturationSum / Double(totalCount),
            Double(lowerDarkCount) / Double(max(lowerCount, 1))
        ]
    }

    private static func normalizedPixels(from image: UIImage, width: Int, height: Int) -> [UInt8]? {
        let size = CGSize(width: width, height: height)
        let renderer = UIGraphicsImageRenderer(size: size)
        let renderedImage = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }

        guard let cgImage = renderedImage.cgImage else {
            return nil
        }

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
            return nil
        }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixels
    }

    private struct StoneComponent {
        var areaRatio = 0.0
        var aspect = 0.0
        var fillRatio = 0.0
        var centerX = 0.0
        var centerY = 0.0
        var darkRatio = 0.0
        var score = 0.0
    }

    private static func bestStoneComponent(
        stoneMask: [Bool],
        darkMask: [Bool],
        width: Int,
        height: Int,
        minX: Int,
        maxX: Int,
        minY: Int,
        maxY: Int
    ) -> StoneComponent {
        var visited = [Bool](repeating: false, count: width * height)
        var best = StoneComponent()

        for y in minY..<maxY {
            for x in minX..<maxX {
                let startIndex = y * width + x
                guard stoneMask[startIndex], !visited[startIndex] else {
                    continue
                }

                var queue = [(x: x, y: y)]
                var head = 0
                var count = 0
                var componentMinX = x
                var componentMaxX = x
                var componentMinY = y
                var componentMaxY = y
                visited[startIndex] = true

                while head < queue.count {
                    let point = queue[head]
                    head += 1
                    count += 1
                    componentMinX = min(componentMinX, point.x)
                    componentMaxX = max(componentMaxX, point.x)
                    componentMinY = min(componentMinY, point.y)
                    componentMaxY = max(componentMaxY, point.y)

                    for neighbor in neighbors(of: point, width: width, height: height) {
                        guard neighbor.x >= minX,
                              neighbor.x < maxX,
                              neighbor.y >= minY,
                              neighbor.y < maxY else {
                            continue
                        }

                        let neighborIndex = neighbor.y * width + neighbor.x
                        guard stoneMask[neighborIndex], !visited[neighborIndex] else {
                            continue
                        }

                        visited[neighborIndex] = true
                        queue.append(neighbor)
                    }
                }

                let component = scoreComponent(
                    count: count,
                    minX: componentMinX,
                    maxX: componentMaxX,
                    minY: componentMinY,
                    maxY: componentMaxY,
                    darkMask: darkMask,
                    width: width,
                    height: height,
                    searchArea: max((maxX - minX) * (maxY - minY), 1)
                )

                if component.score > best.score {
                    best = component
                }
            }
        }

        return best
    }

    private static func scoreComponent(
        count: Int,
        minX: Int,
        maxX: Int,
        minY: Int,
        maxY: Int,
        darkMask: [Bool],
        width: Int,
        height: Int,
        searchArea: Int
    ) -> StoneComponent {
        guard count >= 8 else {
            return StoneComponent()
        }

        let componentWidth = maxX - minX + 1
        let componentHeight = maxY - minY + 1
        let aspect = Double(componentWidth) / Double(max(componentHeight, 1))
        let areaRatio = Double(count) / Double(searchArea)
        let fillRatio = Double(count) / Double(max(componentWidth * componentHeight, 1))
        guard areaRatio <= 0.28, (0.45...2.60).contains(aspect) else {
            return StoneComponent()
        }

        let nearMinX = max(minX - 1, 0)
        let nearMaxX = min(maxX + 1, width - 1)
        let nearMinY = max(minY - 1, 0)
        let nearMaxY = min(maxY + 1, height - 1)
        var darkCount = 0
        var nearCount = 0

        for y in nearMinY...nearMaxY {
            for x in nearMinX...nearMaxX {
                nearCount += 1
                if darkMask[y * width + x] {
                    darkCount += 1
                }
            }
        }

        var score = 0.2
        if areaRatio >= 0.012 { score += 0.2 }
        if areaRatio >= 0.026 { score += 0.2 }
        if areaRatio >= 0.050 { score += 0.2 }
        if darkCount >= 2 { score += 0.2 }

        return StoneComponent(
            areaRatio: areaRatio,
            aspect: aspect,
            fillRatio: fillRatio,
            centerX: Double(minX + maxX) / 2 / Double(width),
            centerY: Double(minY + maxY) / 2 / Double(height),
            darkRatio: Double(darkCount) / Double(max(nearCount, 1)),
            score: min(score, 1.0)
        )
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

    private static func ratio(_ values: [Bool]) -> Double {
        let trueCount = values.reduce(0) { partialResult, value in
            partialResult + (value ? 1 : 0)
        }
        return Double(trueCount) / Double(max(values.count, 1))
    }
}
