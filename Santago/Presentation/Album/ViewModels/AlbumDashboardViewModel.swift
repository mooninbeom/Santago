import Observation
import SwiftUI

@MainActor
@Observable
final class AlbumDashboardViewModel {
    @ObservationIgnored private let appViewModel: AppViewModel

    init(appViewModel: AppViewModel) {
        self.appViewModel = appViewModel
    }

    var records: [HikeRecord] {
        appViewModel.records
    }

    var isUpdatingAlbum: Bool {
        appViewModel.isUpdatingAlbum
    }

    var totalPhotos: Int {
        records.reduce(0) { $0 + $1.photoCount }
    }

    var recordsForArchive: [HikeRecord] {
        records.sorted { $0.startDate > $1.startDate }
    }

    var recentRecordsForArchive: [HikeRecord] {
        Array(recordsForArchive.prefix(5))
    }

    var mountainCount: Int {
        Set(records.map { $0.mountain.albumGroupingID }).count
    }

    var status: AlbumDashboardStatus {
        if appViewModel.isUpdatingAlbum {
            return AlbumDashboardStatus(
                icon: "arrow.triangle.2.circlepath",
                text: appViewModel.albumUpdateMessage ?? "사진첩을 확인하는 중이에요",
                tint: SantagoTheme.sage
            )
        }

        if appViewModel.authorizationStatus == .denied {
            return AlbumDashboardStatus(
                icon: "exclamationmark.triangle.fill",
                text: "설정에서 사진 접근을 허용하면 새 산행 앨범을 가져올 수 있어요",
                tint: SantagoTheme.peach,
                actionTitle: "설정 열기",
                actionKind: .openSettings
            )
        }

        if appViewModel.authorizationStatus == .restricted {
            return AlbumDashboardStatus(
                icon: "exclamationmark.triangle.fill",
                text: "사진 접근이 제한되어 있어요. 설정에서 상태를 확인해 주세요",
                tint: SantagoTheme.peach,
                actionTitle: "설정 확인",
                actionKind: .openSettings
            )
        }

        if let error = appViewModel.albumUpdateError {
            return AlbumDashboardStatus(
                icon: "exclamationmark.triangle.fill",
                text: error,
                tint: SantagoTheme.peach
            )
        }

        if appViewModel.authorizationStatus == .limited {
            return AlbumDashboardStatus(
                icon: "photo.badge.checkmark",
                text: "설정에서 전체 사진 접근으로 바꾸면 더 많은 산행 앨범을 가져올 수 있어요",
                tint: SantagoTheme.sky,
                actionTitle: "설정 열기",
                actionKind: .openSettings
            )
        }

        if let summary = appViewModel.analysisSummary {
            return AlbumDashboardStatus(
                icon: "checkmark.circle.fill",
                text: "최근 업데이트 \(summary.albumCountText)",
                tint: SantagoTheme.sage
            )
        }

        return AlbumDashboardStatus(
            icon: "sparkles",
            text: "사진 접근을 허용하면 앨범이 자동으로 채워져요",
            tint: SantagoTheme.sky
        )
    }

    var mountainCollections: [MountainAlbumCollection] {
        Dictionary(grouping: records, by: { $0.mountain.albumGroupingID })
            .values
            .compactMap { records in
                guard let mountain = records.first?.mountain else {
                    return nil
                }
                return MountainAlbumCollection(mountain: mountain, records: records)
            }
            .sorted { $0.latestDate > $1.latestDate }
    }

    func record(for id: UUID) -> HikeRecord? {
        records.first { $0.id == id }
    }

    func mountainCollection(for groupingID: String) -> MountainAlbumCollection? {
        let records = records.filter { $0.mountain.albumGroupingID == groupingID }
        guard let mountain = records.first?.mountain else {
            return nil
        }
        return MountainAlbumCollection(mountain: mountain, records: records)
    }

    func updateAlbum() {
        Task { await appViewModel.updateAlbum() }
    }
}

struct AlbumDashboardStatus {
    let icon: String
    let text: String
    let tint: Color
    var actionTitle: String? = nil
    var actionKind: AlbumDashboardStatusAction? = nil
}

enum AlbumDashboardStatusAction {
    case openSettings
}
