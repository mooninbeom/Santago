import Observation
import Foundation

@MainActor
@Observable
final class HikeRecordDetailViewModel {
    let record: HikeRecord
    var isExporting = false
    var isShowingExportConfirmation = false
    var isShowingDeleteConfirmation = false
    var selectedPhoto: AlbumPhotoSelection?
    var alert: AlbumDetailAlert?

    @ObservationIgnored private let guideLoader: any MountainGuideLoading
    @ObservationIgnored private let albumExporter: any PhotoAlbumExportingUseCase
    @ObservationIgnored private let recordDeleter: any HikeRecordDeleting

    init(appViewModel: AppViewModel, record: HikeRecord) {
        self.guideLoader = appViewModel
        self.albumExporter = appViewModel
        self.recordDeleter = appViewModel
        self.record = record
    }

    init(
        record: HikeRecord,
        guideLoader: any MountainGuideLoading,
        albumExporter: any PhotoAlbumExportingUseCase,
        recordDeleter: any HikeRecordDeleting
    ) {
        self.guideLoader = guideLoader
        self.albumExporter = albumExporter
        self.recordDeleter = recordDeleter
        self.record = record
    }

    var exportConfirmationActionTitle: String {
        "사진 앱에 앨범 받기"
    }

    var exportConfirmationMessage: String {
        let albumTitle = record.photoAlbumExportTitle
        return """
        사진 앱에 ‘\(albumTitle)’ 앨범을 만들고 이 산행의 사진 \(record.photoCount)장을 담아요. 사진 원본은 이동하거나 삭제하지 않고 그대로 유지돼요. 이미 만든 앨범이면 새로 추가된 사진만 더합니다.
        """
    }

    func guide() -> MountainGuide? {
        guideLoader.guide(for: record.mountain)
    }

    func selectPhoto(localIdentifier: String) {
        selectedPhoto = AlbumPhotoSelection(localIdentifier: localIdentifier)
    }

    func dismissPhotoViewer() {
        selectedPhoto = nil
    }

    func requestAlbumExport() {
        guard !isExporting else {
            return
        }

        isShowingExportConfirmation = true
    }

    func exportAlbum() {
        guard !isExporting else {
            return
        }

        isExporting = true
        Task {
            defer {
                isExporting = false
            }

            do {
                let outcome = try await albumExporter.exportToPhotoAlbum(record: record)
                alert = AlbumDetailAlert(outcome: outcome)
            } catch {
                alert = AlbumDetailAlert(
                    title: "내보내지 못했어요",
                    message: error.localizedDescription
                )
            }
        }
    }

    func moveAlbumToTrash() -> Bool {
        do {
            try recordDeleter.moveRecordToTrash(record)
            return true
        } catch {
            alert = AlbumDetailAlert(
                title: "보관하지 못했어요",
                message: error.localizedDescription
            )
            return false
        }
    }
}
