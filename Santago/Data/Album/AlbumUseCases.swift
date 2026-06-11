import CoreGraphics
import Foundation
import UIKit

@MainActor
final class DefaultAlbumImageLoader: AlbumImageLoading {
    private let imageCache: AlbumImageCaching
    private let photoService: PhotoLibraryServicing
    private let fullImageMemoryCache: NSCache<NSString, UIImage>

    init(
        imageCache: AlbumImageCaching,
        photoService: PhotoLibraryServicing,
        fullImageMemoryCache: NSCache<NSString, UIImage>
    ) {
        self.imageCache = imageCache
        self.photoService = photoService
        self.fullImageMemoryCache = fullImageMemoryCache
    }

    func cachedPreviewImage(for localIdentifier: String) -> UIImage? {
        imageCache.cachedImage(for: localIdentifier)
    }

    func cachedFullImage(for localIdentifier: String) -> UIImage? {
        fullImageMemoryCache.object(forKey: localIdentifier as NSString)
    }

    func thumbnail(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        if let cachedImage = imageCache.cachedImage(for: localIdentifier) {
            return cachedImage
        }

        return await photoService.requestImage(for: localIdentifier, targetSize: targetSize)
    }

    func fullImage(for localIdentifier: String, targetSize: CGSize) async -> UIImage? {
        guard !localIdentifier.isEmpty else {
            return nil
        }

        if let cachedImage = cachedFullImage(for: localIdentifier) {
            return cachedImage
        }

        let image = await photoService.requestAspectFitImage(for: localIdentifier, targetSize: targetSize)
        if let image {
            fullImageMemoryCache.setObject(image, forKey: localIdentifier as NSString)
        }
        return image
    }
}

@MainActor
final class DefaultAlbumPhotoMapLoader: AlbumPhotoMapLoading {
    private let photoService: PhotoLibraryServicing

    init(photoService: PhotoLibraryServicing) {
        self.photoService = photoService
    }

    func photoMapItems(for record: HikeRecord) async -> [AlbumPhotoMapItem] {
        let metadata = await photoService.fetchPhotoMetadata(for: record.photoLocalIdentifiers)

        return metadata.compactMap { photo in
            guard let coordinate = photo.coordinate else {
                return nil
            }

            return AlbumPhotoMapItem(
                id: photo.id,
                localIdentifier: photo.id,
                creationDate: photo.creationDate,
                coordinate: coordinate
            )
        }
    }
}

@MainActor
final class DefaultPhotoAlbumExportUseCase: PhotoAlbumExportingUseCase {
    private let albumExporter: PhotoAlbumExporting

    init(albumExporter: PhotoAlbumExporting) {
        self.albumExporter = albumExporter
    }

    func exportToPhotoAlbum(record: HikeRecord) async throws -> PhotoAlbumExportOutcome {
        try await albumExporter.exportAlbum(record: record)
    }
}
