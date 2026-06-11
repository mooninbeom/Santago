import Observation
import Foundation

@MainActor
@Observable
final class MyPageViewModel {
    @ObservationIgnored private let appViewModel: AppViewModel
    var hiddenAlbums: [TrashedHikeRecord] = []
    var hiddenAlbumStatusMessage: String?
    var isRestoringHiddenAlbum = false

    init(appViewModel: AppViewModel) {
        self.appViewModel = appViewModel
        refreshHiddenAlbums()
    }

    var records: [HikeRecord] {
        appViewModel.records
    }

    var analysisSummary: AnalysisSummary? {
        appViewModel.analysisSummary
    }

    func refreshHiddenAlbums() {
        do {
            hiddenAlbums = try appViewModel.loadTrashedRecords()
            hiddenAlbumStatusMessage = nil
        } catch {
            hiddenAlbums = []
            hiddenAlbumStatusMessage = "보관한 앨범을 불러오지 못했어요."
        }
    }

    func restoreHiddenAlbum(_ record: TrashedHikeRecord) async {
        guard !isRestoringHiddenAlbum else {
            return
        }

        isRestoringHiddenAlbum = true
        defer {
            isRestoringHiddenAlbum = false
        }

        do {
            try await appViewModel.restoreTrashedRecord(record)
            refreshHiddenAlbums()
            hiddenAlbumStatusMessage = "앨범을 복원했어요. 사진 접근 권한이 허용되어 있으면 앨범에 다시 표시돼요."
        } catch {
            refreshHiddenAlbums()
            hiddenAlbumStatusMessage = "앨범을 복원하지 못했어요. 잠시 후 다시 시도해 주세요."
        }
    }
}

@MainActor
@Observable
final class SettingsViewModel {
    @ObservationIgnored private let appViewModel: AppViewModel

    init(appViewModel: AppViewModel) {
        self.appViewModel = appViewModel
    }

    var analysisSummary: AnalysisSummary? {
        appViewModel.analysisSummary
    }

    func updateAlbum() {
        Task { await appViewModel.updateAlbum() }
    }
}
