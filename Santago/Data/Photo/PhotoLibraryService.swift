import Foundation
import Photos
import UIKit

@MainActor
final class PhotoLibraryService: PhotoLibraryServicing {
    private let imageManager = PHCachingImageManager()

    func currentAuthorizationStatus() -> PhotoAccessStatus {
        PHPhotoLibrary.authorizationStatus(for: .readWrite).santagoStatus
    }

    func requestAuthorization() async -> PhotoAccessStatus {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: status.santagoStatus)
            }
        }
    }

    func fetchPhotoMetadata() async -> [PhotoMetadata] {
        let options = PHFetchOptions()
        options.sortDescriptors = [
            NSSortDescriptor(key: "creationDate", ascending: true)
        ]

        let assets = PHAsset.fetchAssets(with: .image, options: options)
        var photos: [PhotoMetadata] = []
        photos.reserveCapacity(assets.count)

        assets.enumerateObjects { asset, _, _ in
            photos.append(PhotoMetadata(
                id: asset.localIdentifier,
                creationDate: asset.creationDate,
                coordinate: asset.location.map {
                    Coordinate(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude)
                }
            ))
        }

        return photos
    }

    func fetchPhotoMetadata(for localIdentifiers: [String]) async -> [PhotoMetadata] {
        let uniqueIdentifiers = localIdentifiers.uniqued()
        guard !uniqueIdentifiers.isEmpty else {
            return []
        }

        let assets = PHAsset.fetchAssets(withLocalIdentifiers: uniqueIdentifiers, options: nil)
        var metadataByID: [String: PhotoMetadata] = [:]
        assets.enumerateObjects { asset, _, _ in
            metadataByID[asset.localIdentifier] = PhotoMetadata(
                id: asset.localIdentifier,
                creationDate: asset.creationDate,
                coordinate: asset.location.map {
                    Coordinate(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude)
                }
            )
        }

        return uniqueIdentifiers.compactMap { metadataByID[$0] }
    }

    func requestImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        await requestImage(
            for: localIdentifier,
            targetSize: targetSize,
            contentMode: .aspectFill
        )
    }

    func requestAspectFitImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        await requestImage(
            for: localIdentifier,
            targetSize: targetSize,
            contentMode: .aspectFit
        )
    }

    private func requestImage(
        for localIdentifier: String,
        targetSize: CGSize,
        contentMode: PHImageContentMode
    ) async -> UIImage? {
        guard !localIdentifier.isEmpty else {
            return nil
        }

        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil)
        guard let asset = assets.firstObject else {
            return nil
        }

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .exact
        options.isNetworkAccessAllowed = true

        return await withCheckedContinuation { continuation in
            let lock = NSLock()
            var didResume = false
            var requestID = PHInvalidImageRequestID

            func resume(with image: UIImage?) {
                lock.lock()
                defer { lock.unlock() }

                guard !didResume else {
                    return
                }

                didResume = true
                continuation.resume(returning: image)
            }

            requestID = imageManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: contentMode,
                options: options
            ) { image, info in
                let wasCancelled = info?[PHImageCancelledKey] as? Bool ?? false
                let error = info?[PHImageErrorKey] as? Error

                if let image {
                    resume(with: image)
                    return
                }

                if wasCancelled || error != nil {
                    resume(with: nil)
                }
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                if requestID != PHInvalidImageRequestID {
                    self.imageManager.cancelImageRequest(requestID)
                }
                resume(with: nil)
            }
        }
    }
}

#if targetEnvironment(simulator)
@MainActor
final class SimulatorPhotoLibraryService: PhotoLibraryServicing {
    private let mountainsByID: [String: Mountain]

    init(mountains: [Mountain]) {
        mountainsByID = Dictionary(uniqueKeysWithValues: mountains.map { ($0.id, $0) })
    }

    func currentAuthorizationStatus() -> PhotoAccessStatus {
        .authorized
    }

    func requestAuthorization() async -> PhotoAccessStatus {
        .authorized
    }

    func fetchPhotoMetadata() async -> [PhotoMetadata] {
        let palgongsan = mountain(id: "palgongsan")
        let gayasan = mountain(id: "gayasan")
        let seoraksan = mountain(id: "seoraksan")

        return [
            makePhotos(
                prefix: "sim-palgongsan-feb",
                mountain: palgongsan,
                start: fixedDate(year: 2026, month: 2, day: 12, hour: 9),
                hourOffsets: [0, 1.5, 3, 27, 29, 31]
            ),
            makePhotos(
                prefix: "sim-gayasan-mar",
                mountain: gayasan,
                start: fixedDate(year: 2026, month: 3, day: 8, hour: 10),
                hourOffsets: [0, 0.75, 1.5, 3, 5]
            ),
            makePhotos(
                prefix: "sim-seoraksan-apr",
                mountain: seoraksan,
                start: fixedDate(year: 2026, month: 4, day: 20, hour: 7),
                hourOffsets: [0, 2, 4, 8, 24, 26, 30]
            ),
            makePhotos(
                prefix: "sim-palgongsan-may",
                mountain: palgongsan,
                start: fixedDate(year: 2026, month: 5, day: 5, hour: 8),
                hourOffsets: [0, 1.5, 3, 4.5]
            ),
            [
                PhotoMetadata(
                    id: "sim-no-location-01",
                    creationDate: fixedDate(year: 2026, month: 5, day: 7, hour: 13),
                    coordinate: nil
                ),
                PhotoMetadata(
                    id: "sim-no-date-01",
                    creationDate: nil,
                    coordinate: palgongsan.coordinate
                ),
                PhotoMetadata(
                    id: "sim-unmatched-seoul-01",
                    creationDate: fixedDate(year: 2026, month: 5, day: 9, hour: 15),
                    coordinate: Coordinate(latitude: 37.5665, longitude: 126.9780)
                )
            ]
        ]
        .flatMap { $0 }
    }

    func fetchPhotoMetadata(for localIdentifiers: [String]) async -> [PhotoMetadata] {
        let metadataByID = Dictionary(uniqueKeysWithValues: await fetchPhotoMetadata().map { ($0.id, $0) })
        return localIdentifiers.uniqued().compactMap { metadataByID[$0] }
    }

    func requestImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        guard localIdentifier.hasPrefix("sim-") else {
            return nil
        }

        let size = CGSize(
            width: max(targetSize.width, 320),
            height: max(targetSize.height, 240)
        )
        return Self.makeLandscapeImage(for: localIdentifier, size: size)
    }

    func requestAspectFitImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        await requestImage(for: localIdentifier, targetSize: targetSize)
    }

    private func mountain(id: String) -> Mountain {
        mountainsByID[id] ?? MountainStore.fallbackMountains.first { $0.id == id } ?? MountainStore.fallbackMountains[0]
    }

    private func makePhotos(
        prefix: String,
        mountain: Mountain,
        start: Date,
        hourOffsets: [Double]
    ) -> [PhotoMetadata] {
        hourOffsets.enumerated().map { index, hourOffset in
            PhotoMetadata(
                id: "\(prefix)-\(String(format: "%02d", index + 1))",
                creationDate: start.addingTimeInterval(hourOffset * 60 * 60),
                coordinate: coordinate(near: mountain, index: index)
            )
        }
    }

    private func coordinate(near mountain: Mountain, index: Int) -> Coordinate {
        let latitudeOffset = Double((index % 3) - 1) * 0.0018
        let longitudeOffset = Double((index % 4) - 1) * 0.0016
        return Coordinate(
            latitude: mountain.latitude + latitudeOffset,
            longitude: mountain.longitude + longitudeOffset
        )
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

    private static func makeLandscapeImage(for identifier: String, size: CGSize) -> UIImage {
        let palette = palette(for: identifier)
        let scene = sceneFeatures(for: identifier)
        let renderer = UIGraphicsImageRenderer(size: size)

        return renderer.image { context in
            let cgContext = context.cgContext
            let bounds = CGRect(origin: .zero, size: size)

            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [palette.skyTop.cgColor, palette.skyBottom.cgColor] as CFArray,
                locations: [0, 1]
            )
            if let gradient {
                cgContext.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: size.width * 0.15, y: 0),
                    end: CGPoint(x: size.width * 0.85, y: size.height),
                    options: []
                )
            } else {
                palette.skyBottom.setFill()
                cgContext.fill(bounds)
            }

            UIColor.white.withAlphaComponent(0.38).setFill()
            UIBezierPath(ovalIn: CGRect(
                x: size.width * 0.66,
                y: size.height * 0.12,
                width: size.width * 0.18,
                height: size.width * 0.18
            )).fill()

            drawRidge(
                in: cgContext,
                size: size,
                yBase: size.height * 0.70,
                peaks: [0.02, 0.20, 0.38, 0.58, 0.78, 1.03],
                color: palette.backRidge
            )
            drawRidge(
                in: cgContext,
                size: size,
                yBase: size.height * 0.84,
                peaks: [-0.04, 0.16, 0.33, 0.52, 0.72, 1.05],
                color: palette.frontRidge
            )

            UIColor.white.withAlphaComponent(0.24).setStroke()
            let trail = UIBezierPath()
            trail.move(to: CGPoint(x: size.width * 0.18, y: size.height * 0.86))
            trail.addCurve(
                to: CGPoint(x: size.width * 0.66, y: size.height * 0.62),
                controlPoint1: CGPoint(x: size.width * 0.30, y: size.height * 0.76),
                controlPoint2: CGPoint(x: size.width * 0.48, y: size.height * 0.76)
            )
            trail.lineWidth = max(size.width * 0.012, 4)
            trail.lineCapStyle = .round
            trail.stroke()

            if scene.hasSummitMarker {
                drawSummitMarker(
                    in: cgContext,
                    size: size,
                    mountainName: scene.mountainName
                )
            }

            if scene.hasPerson {
                drawHiker(in: cgContext, size: size, xRatio: scene.hasSummitMarker ? 0.65 : 0.36)
            }
        }
    }

    private static func drawRidge(
        in context: CGContext,
        size: CGSize,
        yBase: CGFloat,
        peaks: [CGFloat],
        color: UIColor
    ) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 0, y: size.height))
        path.addLine(to: CGPoint(x: 0, y: yBase))

        for (index, xRatio) in peaks.enumerated() {
            let peakHeight = index.isMultiple(of: 2) ? size.height * 0.28 : size.height * 0.18
            path.addLine(to: CGPoint(x: size.width * xRatio, y: yBase - peakHeight))
            path.addLine(to: CGPoint(x: size.width * min(xRatio + 0.16, 1.08), y: yBase))
        }

        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.close()
        color.setFill()
        path.fill()
    }

    private static func drawSummitMarker(
        in context: CGContext,
        size: CGSize,
        mountainName: String
    ) {
        let markerRect = CGRect(
            x: size.width * 0.33,
            y: size.height * 0.47,
            width: size.width * 0.28,
            height: size.height * 0.24
        )
        let markerPath = UIBezierPath(
            roundedRect: markerRect,
            cornerRadius: min(markerRect.width, markerRect.height) * 0.16
        )

        UIColor(red: 0.88, green: 0.84, blue: 0.75, alpha: 1).setFill()
        markerPath.fill()
        UIColor(red: 0.34, green: 0.34, blue: 0.29, alpha: 1).withAlphaComponent(0.55).setStroke()
        markerPath.lineWidth = max(size.width * 0.004, 2)
        markerPath.stroke()

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: max(size.width * 0.032, 18), weight: .heavy),
            .foregroundColor: UIColor(red: 0.18, green: 0.26, blue: 0.22, alpha: 1),
            .paragraphStyle: paragraphStyle
        ]
        let captionAttributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: max(size.width * 0.019, 12), weight: .bold),
            .foregroundColor: UIColor(red: 0.24, green: 0.31, blue: 0.27, alpha: 1),
            .paragraphStyle: paragraphStyle
        ]

        NSString(string: mountainName).draw(
            in: markerRect.insetBy(dx: markerRect.width * 0.08, dy: markerRect.height * 0.23),
            withAttributes: titleAttributes
        )
        NSString(string: "정상").draw(
            in: CGRect(
                x: markerRect.minX,
                y: markerRect.maxY - markerRect.height * 0.34,
                width: markerRect.width,
                height: markerRect.height * 0.24
            ),
            withAttributes: captionAttributes
        )
    }

    private static func drawHiker(in context: CGContext, size: CGSize, xRatio: CGFloat) {
        let baseX = size.width * xRatio
        let baseY = size.height * 0.74
        let scale = max(size.width * 0.055, 30)

        let hikerColor = UIColor(red: 0.12, green: 0.22, blue: 0.18, alpha: 1)
        hikerColor.setFill()
        hikerColor.setStroke()
        UIBezierPath(ovalIn: CGRect(
            x: baseX - scale * 0.16,
            y: baseY - scale * 1.62,
            width: scale * 0.32,
            height: scale * 0.32
        )).fill()

        let body = UIBezierPath(roundedRect: CGRect(
            x: baseX - scale * 0.15,
            y: baseY - scale * 1.25,
            width: scale * 0.30,
            height: scale * 0.58
        ), cornerRadius: scale * 0.12)
        body.fill()

        let legPath = UIBezierPath()
        legPath.move(to: CGPoint(x: baseX - scale * 0.08, y: baseY - scale * 0.68))
        legPath.addLine(to: CGPoint(x: baseX - scale * 0.34, y: baseY))
        legPath.move(to: CGPoint(x: baseX + scale * 0.08, y: baseY - scale * 0.68))
        legPath.addLine(to: CGPoint(x: baseX + scale * 0.32, y: baseY))
        legPath.lineWidth = max(scale * 0.10, 4)
        legPath.lineCapStyle = .round
        legPath.stroke(with: .normal, alpha: 1)

        UIColor.white.withAlphaComponent(0.64).setStroke()
        let polePath = UIBezierPath()
        polePath.move(to: CGPoint(x: baseX + scale * 0.30, y: baseY - scale * 1.18))
        polePath.addLine(to: CGPoint(x: baseX + scale * 0.54, y: baseY))
        polePath.lineWidth = max(scale * 0.035, 2)
        polePath.lineCapStyle = .round
        polePath.stroke()
    }

    private static func sceneFeatures(for identifier: String) -> (
        mountainName: String,
        hasSummitMarker: Bool,
        hasPerson: Bool
    ) {
        let index = photoIndex(from: identifier)
        return (
            mountainName: mountainName(for: identifier),
            hasSummitMarker: [3, 4].contains(index),
            hasPerson: [2, 4, 5].contains(index)
        )
    }

    private static func photoIndex(from identifier: String) -> Int {
        guard let lastComponent = identifier.split(separator: "-").last,
              let index = Int(lastComponent) else {
            return 1
        }

        return index
    }

    private static func mountainName(for identifier: String) -> String {
        if identifier.contains("palgongsan") {
            return "팔공산"
        }

        if identifier.contains("gayasan") {
            return "가야산"
        }

        if identifier.contains("seoraksan") {
            return "설악산"
        }

        return "산타고"
    }

    private static func palette(for identifier: String) -> (
        skyTop: UIColor,
        skyBottom: UIColor,
        backRidge: UIColor,
        frontRidge: UIColor
    ) {
        if identifier.contains("seoraksan") {
            return (
                UIColor(red: 0.70, green: 0.84, blue: 0.92, alpha: 1),
                UIColor(red: 0.93, green: 0.91, blue: 0.80, alpha: 1),
                UIColor(red: 0.40, green: 0.55, blue: 0.52, alpha: 1),
                UIColor(red: 0.18, green: 0.34, blue: 0.29, alpha: 1)
            )
        }

        if identifier.contains("gayasan") {
            return (
                UIColor(red: 0.78, green: 0.88, blue: 0.79, alpha: 1),
                UIColor(red: 0.98, green: 0.86, blue: 0.72, alpha: 1),
                UIColor(red: 0.49, green: 0.64, blue: 0.43, alpha: 1),
                UIColor(red: 0.24, green: 0.42, blue: 0.29, alpha: 1)
            )
        }

        return (
            UIColor(red: 0.73, green: 0.87, blue: 0.91, alpha: 1),
            UIColor(red: 0.98, green: 0.82, blue: 0.69, alpha: 1),
            UIColor(red: 0.54, green: 0.66, blue: 0.48, alpha: 1),
            UIColor(red: 0.20, green: 0.40, blue: 0.30, alpha: 1)
        )
    }
}
#endif

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

private extension PHAuthorizationStatus {
    var santagoStatus: PhotoAccessStatus {
        switch self {
        case .notDetermined:
            .notDetermined
        case .restricted:
            .restricted
        case .denied:
            .denied
        case .authorized:
            .authorized
        case .limited:
            .limited
        @unknown default:
            .denied
        }
    }
}
