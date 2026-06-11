import Foundation
import SwiftData

@Model
final class StoredHikeRecord {
    @Attribute(.unique) var id: UUID
    var mountainID: String
    var blackYak100Order: Int?
    var mountainName: String
    var mountainRegionName: String?
    var mountainLatitude: Double
    var mountainLongitude: Double
    var matchingRadiusMeters: Double
    var elevationMeters: Int?
    var certificationPeakName: String?
    var mountainAddress: String?
    var primaryTrailName: String?
    var mountainSummary: String?
    var isNationalPark: Bool
    var nationalParkName: String?
    var isBlackYak100: Bool
    var characterAssetName: String?
    var flagshipSpeciesName: String?
    var sourceReference: String?
    var startDate: Date
    var endDate: Date
    var coverPhotoID: String
    var photoIDsStorage: String
    var createdAt: Date

    init(record: HikeRecord, createdAt: Date = .now) {
        id = record.id
        mountainID = record.mountain.id
        blackYak100Order = record.mountain.blackYak100Order
        mountainName = record.mountain.albumDisplayName
        mountainRegionName = record.mountain.regionName
        mountainLatitude = record.mountain.latitude
        mountainLongitude = record.mountain.longitude
        matchingRadiusMeters = record.mountain.matchingRadiusMeters
        elevationMeters = record.mountain.elevationMeters
        certificationPeakName = record.mountain.certificationPeakName
        mountainAddress = record.mountain.address
        primaryTrailName = record.mountain.primaryTrailName
        mountainSummary = record.mountain.summary
        isNationalPark = record.mountain.isNationalPark
        nationalParkName = record.mountain.nationalParkName
        isBlackYak100 = record.mountain.isBlackYak100
        characterAssetName = record.characterAssetName
        flagshipSpeciesName = record.mountain.flagshipSpeciesName
        sourceReference = record.mountain.sourceReference
        startDate = record.startDate
        endDate = record.endDate
        coverPhotoID = record.coverPhotoID
        photoIDsStorage = record.photoLocalIdentifiers.joined(separator: "\n")
        self.createdAt = createdAt
    }

    func update(with record: HikeRecord) {
        mountainID = record.mountain.id
        blackYak100Order = record.mountain.blackYak100Order
        mountainName = record.mountain.name
        mountainRegionName = record.mountain.regionName
        mountainLatitude = record.mountain.latitude
        mountainLongitude = record.mountain.longitude
        matchingRadiusMeters = record.mountain.matchingRadiusMeters
        elevationMeters = record.mountain.elevationMeters
        certificationPeakName = record.mountain.certificationPeakName
        mountainAddress = record.mountain.address
        primaryTrailName = record.mountain.primaryTrailName
        mountainSummary = record.mountain.summary
        isNationalPark = record.mountain.isNationalPark
        nationalParkName = record.mountain.nationalParkName
        isBlackYak100 = record.mountain.isBlackYak100
        characterAssetName = record.characterAssetName
        flagshipSpeciesName = record.mountain.flagshipSpeciesName
        sourceReference = record.mountain.sourceReference
        startDate = record.startDate
        endDate = record.endDate
        coverPhotoID = record.coverPhotoID
        photoIDsStorage = record.photoLocalIdentifiers.joined(separator: "\n")
    }

    var record: HikeRecord {
        let mountain = Mountain(
            id: mountainID,
            blackYak100Order: blackYak100Order,
            name: mountainName,
            regionName: mountainRegionName,
            latitude: mountainLatitude,
            longitude: mountainLongitude,
            matchingRadiusMeters: matchingRadiusMeters,
            elevationMeters: elevationMeters,
            certificationPeakName: certificationPeakName,
            address: mountainAddress,
            primaryTrailName: primaryTrailName,
            summary: mountainSummary,
            isNationalPark: isNationalPark,
            nationalParkName: nationalParkName,
            isBlackYak100: isBlackYak100,
            characterAssetName: characterAssetName,
            flagshipSpeciesName: flagshipSpeciesName,
            sourceReference: sourceReference
        )

        return HikeRecord(
            id: id,
            mountain: mountain,
            startDate: startDate,
            endDate: endDate,
            photoLocalIdentifiers: photoIDsStorage
                .split(separator: "\n")
                .map(String.init),
            coverPhotoID: coverPhotoID,
            characterAssetName: characterAssetName
        )
    }
}

@Model
final class StoredAnalysisSummary {
    @Attribute(.unique) var id: UUID
    var totalPhotoCount: Int
    var photosWithoutLocationCount: Int
    var photosWithoutDateCount: Int
    var matchedPhotoCount: Int
    var generatedRecordCount: Int
    var analyzedAt: Date

    init(summary: AnalysisSummary) {
        id = UUID()
        totalPhotoCount = summary.totalPhotoCount
        photosWithoutLocationCount = summary.photosWithoutLocationCount
        photosWithoutDateCount = summary.photosWithoutDateCount
        matchedPhotoCount = summary.matchedPhotoCount
        generatedRecordCount = summary.generatedRecordCount
        analyzedAt = summary.analyzedAt
    }

    var summary: AnalysisSummary {
        AnalysisSummary(
            totalPhotoCount: totalPhotoCount,
            photosWithoutLocationCount: photosWithoutLocationCount,
            photosWithoutDateCount: photosWithoutDateCount,
            matchedPhotoCount: matchedPhotoCount,
            generatedRecordCount: generatedRecordCount,
            analyzedAt: analyzedAt
        )
    }
}

@Model
final class StoredTrashedHikeRecord {
    @Attribute(.unique) var id: UUID
    var mountainID: String
    var mountainName: String
    var startDate: Date
    var endDate: Date
    var photoIDsStorage: String
    var deletedAt: Date

    init(record: HikeRecord, deletedAt: Date = .now) {
        id = record.id
        mountainID = record.mountain.albumGroupingID
        mountainName = record.mountain.name
        startDate = record.startDate
        endDate = record.endDate
        photoIDsStorage = record.photoLocalIdentifiers.joined(separator: "\n")
        self.deletedAt = deletedAt
    }

    var photoLocalIdentifiers: [String] {
        photoIDsStorage
            .split(separator: "\n")
            .map(String.init)
    }

    var trashedRecord: TrashedHikeRecord {
        TrashedHikeRecord(
            id: id,
            mountainID: mountainID,
            mountainName: mountainName,
            startDate: startDate,
            endDate: endDate,
            photoLocalIdentifiers: photoLocalIdentifiers,
            deletedAt: deletedAt
        )
    }
}

@Model
final class StoredPendingHikeCandidateRecord {
    @Attribute(.unique) var id: UUID
    var mountainID: String
    var startDate: Date
    var endDate: Date
    var coverPhotoID: String
    var photoIDsStorage: String
    var createdAt: Date

    init(record: HikeRecord, createdAt: Date = .now) {
        id = record.id
        mountainID = record.mountain.id
        startDate = record.startDate
        endDate = record.endDate
        coverPhotoID = record.coverPhotoID
        photoIDsStorage = record.photoLocalIdentifiers.joined(separator: "\n")
        self.createdAt = createdAt
    }

    var photoLocalIdentifiers: [String] {
        photoIDsStorage
            .split(separator: "\n")
            .map(String.init)
    }

    func record(mountain: Mountain) -> HikeRecord {
        HikeRecord(
            id: id,
            mountain: mountain,
            startDate: startDate,
            endDate: endDate,
            photoLocalIdentifiers: photoLocalIdentifiers,
            coverPhotoID: coverPhotoID,
            characterAssetName: mountain.characterAssetName
        )
    }
}
