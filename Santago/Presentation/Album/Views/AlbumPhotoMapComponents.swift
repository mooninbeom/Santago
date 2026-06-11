import Foundation
import SwiftUI

enum AlbumMapBoundarySourceKind: Equatable {
    case mountainBoundary
    case nationalParkBoundary
    case radiusFallback
}

struct AlbumMapBoundaryOverlay: Equatable {
    let rings: [[Coordinate]]
    let sourceKind: AlbumMapBoundarySourceKind
    let displayName: String

    var coordinatesForFit: [Coordinate] {
        rings.flatMap { $0 }
    }

    var signature: String {
        let ringSignature = rings
            .map { ring in
                guard let first = ring.first, let last = ring.last else {
                    return "0"
                }

                return "\(ring.count):\(first.latitude):\(first.longitude):\(last.latitude):\(last.longitude)"
            }
            .joined(separator: "|")

        return "\(sourceKind):\(displayName):\(ringSignature)"
    }

    static func resolve(
        for mountain: Mountain,
        mountainBoundaries: [MountainBoundary] = MountainBoundaryStore.load(),
        nationalParkBoundaries: [NationalParkBoundary] = NationalParkBoundaryStore.load()
    ) -> AlbumMapBoundaryOverlay {
        if let nationalParkName = mountain.normalizedNationalParkName {
            guard let nationalParkBoundary = nationalParkBoundaries.first(where: { $0.parkName == nationalParkName }) else {
                return AlbumMapBoundaryOverlay(
                    rings: [],
                    sourceKind: .nationalParkBoundary,
                    displayName: nationalParkName
                )
            }

            return AlbumMapBoundaryOverlay(
                rings: nationalParkBoundary.rings,
                sourceKind: .nationalParkBoundary,
                displayName: nationalParkBoundary.parkName
            )
        }

        if let mountainBoundary = mountainBoundaries.first(where: { $0.mountainId == mountain.id }) {
            return AlbumMapBoundaryOverlay(
                rings: mountainBoundary.rings,
                sourceKind: .mountainBoundary,
                displayName: mountain.albumDisplayName
            )
        }

        return AlbumMapBoundaryOverlay(
            rings: [radiusRing(center: mountain.coordinate, radiusMeters: mountain.matchingRadiusMeters)],
            sourceKind: .radiusFallback,
            displayName: "\(mountain.albumDisplayName) 인식 범위"
        )
    }

    static func resolveForAlbum(
        for mountain: Mountain,
        mountainBoundaries: [MountainBoundary] = MountainBoundaryStore.load(),
        nationalParkBoundaries: [NationalParkBoundary] = NationalParkBoundaryStore.load()
    ) -> AlbumMapBoundaryOverlay {
        return resolve(
            for: mountain,
            mountainBoundaries: mountainBoundaries,
            nationalParkBoundaries: nationalParkBoundaries
        )
    }

    private static func radiusRing(center: Coordinate, radiusMeters: Double, pointCount: Int = 96) -> [Coordinate] {
        let earthRadiusMeters = 6_371_000.0
        let angularDistance = max(radiusMeters, 100) / earthRadiusMeters
        let centerLatitude = center.latitude * .pi / 180
        let centerLongitude = center.longitude * .pi / 180

        var ring = (0..<pointCount).map { index in
            let bearing = 2 * Double.pi * Double(index) / Double(pointCount)
            let latitude = asin(
                sin(centerLatitude) * cos(angularDistance)
                    + cos(centerLatitude) * sin(angularDistance) * cos(bearing)
            )
            let longitude = centerLongitude + atan2(
                sin(bearing) * sin(angularDistance) * cos(centerLatitude),
                cos(angularDistance) - sin(centerLatitude) * sin(latitude)
            )

            return Coordinate(
                latitude: latitude * 180 / .pi,
                longitude: longitude * 180 / .pi
            )
        }

        if let first = ring.first {
            ring.append(first)
        }

        return ring
    }
}

struct SelectedPhotoMapCallout: View {
    let model: HikeLibraryModel
    let item: AlbumPhotoMapItem
    let index: Int

    var body: some View {
        HStack(spacing: 10) {
            PhotoThumbnailView(
                model: model,
                localIdentifier: item.localIdentifier,
                targetSize: CGSize(width: 180, height: 180)
            )
            .frame(width: 54, height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text("사진 \(index)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)

                Text(item.creationDate?.mapDisplayText ?? "촬영 날짜 없음")
                    .font(.caption)
                    .foregroundStyle(SantagoTheme.mutedText)
            }
            Spacer(minLength: 8)
        }
        .padding(10)
        .frame(maxWidth: 240)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.62), lineWidth: 1)
        }
    }
}


extension Date {
    var mapDisplayText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "M월 d일 HH:mm"
        return formatter.string(from: self)
    }
}
