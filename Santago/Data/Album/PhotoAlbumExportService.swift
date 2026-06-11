import Foundation
import Photos

enum PhotoAlbumExportError: LocalizedError {
    case photoAccessDenied
    case noPhotoAssets
    case unableToCreateAlbum

    var errorDescription: String? {
        switch self {
        case .photoAccessDenied:
            return "사진 앱에 앨범을 만들 권한이 필요해요."
        case .noPhotoAssets:
            return "사진 앱에서 내보낼 사진을 찾지 못했어요."
        case .unableToCreateAlbum:
            return "사진 앱 앨범을 만들지 못했어요."
        }
    }
}

@MainActor
final class PhotoAlbumExportService: PhotoAlbumExporting {
    func exportAlbum(record: HikeRecord) async throws -> PhotoAlbumExportOutcome {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        let authorizedStatus: PHAuthorizationStatus

        if status == .notDetermined {
            authorizedStatus = await withCheckedContinuation { continuation in
                PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                    continuation.resume(returning: status)
                }
            }
        } else {
            authorizedStatus = status
        }

        guard authorizedStatus == .authorized || authorizedStatus == .limited else {
            throw PhotoAlbumExportError.photoAccessDenied
        }

        let title = record.photoAlbumExportTitle
        let existingCollection = Self.fetchAlbum(title: title)
        let assets = Self.fetchAssets(localIdentifiers: record.photoLocalIdentifiers)
        guard assets.count > 0 else {
            throw PhotoAlbumExportError.noPhotoAssets
        }

        if let existingCollection {
            let existingIdentifiers = Self.assetIdentifiers(in: existingCollection)
            let missingAssets = assets.filter { !existingIdentifiers.contains($0.localIdentifier) }

            guard !missingAssets.isEmpty else {
                return .alreadyUpToDate(albumTitle: title)
            }

            try await Self.performChanges {
                guard let request = PHAssetCollectionChangeRequest(for: existingCollection) else {
                    return
                }
                request.addAssets(missingAssets as NSArray)
            }

            return .updated(albumTitle: title, addedCount: missingAssets.count)
        }

        try await Self.performChanges {
            let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: title)
            request.addAssets(assets as NSArray)
        }

        return .created(albumTitle: title, addedCount: assets.count)
    }

    private static func fetchAlbum(title: String) -> PHAssetCollection? {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "title = %@", title)
        return PHAssetCollection
            .fetchAssetCollections(with: .album, subtype: .albumRegular, options: options)
            .firstObject
    }

    private static func fetchAssets(localIdentifiers: [String]) -> [PHAsset] {
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: localIdentifiers, options: nil)
        var assetsByID: [String: PHAsset] = [:]
        fetchResult.enumerateObjects { asset, _, _ in
            assetsByID[asset.localIdentifier] = asset
        }

        return localIdentifiers.compactMap { assetsByID[$0] }
    }

    private static func assetIdentifiers(in collection: PHAssetCollection) -> Set<String> {
        let fetchResult = PHAsset.fetchAssets(in: collection, options: nil)
        var identifiers = Set<String>()
        fetchResult.enumerateObjects { asset, _, _ in
            identifiers.insert(asset.localIdentifier)
        }
        return identifiers
    }

    private static func performChanges(_ changes: @escaping () -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges(changes) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: PhotoAlbumExportError.unableToCreateAlbum)
                }
            }
        }
    }
}

@MainActor
struct NoOpPhotoAlbumExporter: PhotoAlbumExporting {
    func exportAlbum(record: HikeRecord) async throws -> PhotoAlbumExportOutcome {
        .alreadyUpToDate(albumTitle: record.photoAlbumExportTitle)
    }
}

#if targetEnvironment(simulator)
@MainActor
final class SimulatorPhotoAlbumExporter: PhotoAlbumExporting {
    private var exportedPhotoIDsByTitle: [String: Set<String>] = [:]

    func exportAlbum(record: HikeRecord) async throws -> PhotoAlbumExportOutcome {
        let title = record.photoAlbumExportTitle
        let currentPhotoIDs = Set(record.photoLocalIdentifiers)

        guard let exportedPhotoIDs = exportedPhotoIDsByTitle[title] else {
            exportedPhotoIDsByTitle[title] = currentPhotoIDs
            return .created(albumTitle: title, addedCount: currentPhotoIDs.count)
        }

        let missingPhotoIDs = currentPhotoIDs.subtracting(exportedPhotoIDs)
        guard !missingPhotoIDs.isEmpty else {
            return .alreadyUpToDate(albumTitle: title)
        }

        exportedPhotoIDsByTitle[title] = exportedPhotoIDs.union(currentPhotoIDs)
        return .updated(albumTitle: title, addedCount: missingPhotoIDs.count)
    }
}
#endif
