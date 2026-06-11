import CoreLocation
import Foundation

struct Coordinate: Codable, Hashable, Sendable {
    let latitude: Double
    let longitude: Double

    var location: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }

    var locationCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct Mountain: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let blackYak100Order: Int?
    let name: String
    let regionName: String?
    let latitude: Double
    let longitude: Double
    let matchingRadiusMeters: Double
    let elevationMeters: Int?
    let certificationPeakName: String?
    let address: String?
    let primaryTrailName: String?
    let summary: String?
    let isNationalPark: Bool
    let nationalParkName: String?
    let isBlackYak100: Bool
    let characterAssetName: String?
    let flagshipSpeciesName: String?
    let sourceReference: String?

    init(
        id: String,
        blackYak100Order: Int? = nil,
        name: String,
        regionName: String? = nil,
        latitude: Double,
        longitude: Double,
        matchingRadiusMeters: Double,
        elevationMeters: Int? = nil,
        certificationPeakName: String? = nil,
        address: String? = nil,
        primaryTrailName: String? = nil,
        summary: String? = nil,
        isNationalPark: Bool,
        nationalParkName: String? = nil,
        isBlackYak100: Bool,
        characterAssetName: String?,
        flagshipSpeciesName: String?,
        sourceReference: String? = nil
    ) {
        self.id = id
        self.blackYak100Order = blackYak100Order
        self.name = name
        self.regionName = regionName
        self.latitude = latitude
        self.longitude = longitude
        self.matchingRadiusMeters = matchingRadiusMeters
        self.elevationMeters = elevationMeters
        self.certificationPeakName = certificationPeakName
        self.address = address
        self.primaryTrailName = primaryTrailName
        self.summary = summary
        self.isNationalPark = isNationalPark
        self.nationalParkName = nationalParkName
        self.isBlackYak100 = isBlackYak100
        self.characterAssetName = characterAssetName
        self.flagshipSpeciesName = flagshipSpeciesName
        self.sourceReference = sourceReference
    }

    var coordinate: Coordinate {
        Coordinate(latitude: latitude, longitude: longitude)
    }

    var albumDisplayName: String {
        guard isNationalPark else {
            return name
        }

        if let nationalParkName, !nationalParkName.isEmpty {
            let trimmedName = nationalParkName.trimmingCharacters(in: .whitespacesAndNewlines)

            if trimmedName.hasSuffix("국립공원") {
                let baseName = trimmedName
                    .replacingOccurrences(of: "국립공원", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return "\(baseName) 국립공원"
            }

            return "\(trimmedName) 국립공원"
        }

        return "\(name) 국립공원"
    }

    var albumGroupingID: String {
        guard let nationalParkName = normalizedNationalParkName else {
            return id
        }

        return "nationalPark:\(nationalParkName)"
    }

    var normalizedNationalParkName: String? {
        guard isNationalPark,
              let nationalParkName,
              !nationalParkName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }

        return nationalParkName.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct PhotoMetadata: Identifiable, Hashable, Sendable {
    let id: String
    let creationDate: Date?
    let coordinate: Coordinate?
}

struct AlbumPhotoMapItem: Identifiable, Hashable {
    let id: String
    let localIdentifier: String
    let creationDate: Date?
    let coordinate: Coordinate
}

struct HikeRecord: Identifiable, Hashable {
    let id: UUID
    let mountain: Mountain
    let startDate: Date
    let endDate: Date
    let photoLocalIdentifiers: [String]
    let coverPhotoID: String
    let characterAssetName: String?

    var photoCount: Int {
        photoLocalIdentifiers.count
    }

    var photoAlbumExportTitle: String {
        "산타고 - \(mountain.albumDisplayName) \(exportDateText)"
    }

    private var exportDateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: startDate)
    }
}

struct TrashedHikeRecord: Identifiable, Hashable {
    let id: UUID
    let mountainID: String
    let mountainName: String
    let startDate: Date
    let endDate: Date
    let photoLocalIdentifiers: [String]
    let deletedAt: Date

    init(
        id: UUID,
        mountainID: String,
        mountainName: String,
        startDate: Date,
        endDate: Date,
        photoLocalIdentifiers: [String],
        deletedAt: Date
    ) {
        self.id = id
        self.mountainID = mountainID
        self.mountainName = mountainName
        self.startDate = startDate
        self.endDate = endDate
        self.photoLocalIdentifiers = photoLocalIdentifiers
        self.deletedAt = deletedAt
    }

    init(record: HikeRecord, deletedAt: Date = .now) {
        self.init(
            id: record.id,
            mountainID: record.mountain.id,
            mountainName: record.mountain.albumDisplayName,
            startDate: record.startDate,
            endDate: record.endDate,
            photoLocalIdentifiers: record.photoLocalIdentifiers,
            deletedAt: deletedAt
        )
    }

    var photoCount: Int {
        photoLocalIdentifiers.count
    }
}

struct AnalysisSummary: Equatable {
    let totalPhotoCount: Int
    let photosWithoutLocationCount: Int
    let photosWithoutDateCount: Int
    let matchedPhotoCount: Int
    let generatedRecordCount: Int
    let analyzedAt: Date
}

struct AnalysisProgressCount: Equatable {
    let completedCount: Int
    let totalCount: Int

    var fraction: Double {
        let safeTotal = max(totalCount, 0)
        guard safeTotal > 0 else {
            return 0
        }

        let safeCompleted = min(max(completedCount, 0), safeTotal)
        return Double(safeCompleted) / Double(safeTotal)
    }

    var displayText: String {
        let safeTotal = max(totalCount, 0)
        let safeCompleted = min(max(completedCount, 0), safeTotal)
        return "\(safeCompleted)/\(safeTotal)"
    }
}

enum PhotoAlbumExportOutcome: Equatable {
    case created(albumTitle: String, addedCount: Int)
    case updated(albumTitle: String, addedCount: Int)
    case alreadyUpToDate(albumTitle: String)
}

enum PhotoAccessStatus: Equatable {
    case notDetermined
    case authorized
    case limited
    case denied
    case restricted

    var allowsRead: Bool {
        self == .authorized || self == .limited
    }
}

enum AnalysisState: Equatable {
    case idle
    case needsPermission
    case analyzing(String)
    case ready
    case empty
    case failed(String)
}

struct HikeGroupingResult {
    let records: [HikeRecord]
    let photosWithoutLocationCount: Int
    let photosWithoutDateCount: Int
    let unmatchedLocationPhotoCount: Int
    let matchedPhotoCount: Int
}
