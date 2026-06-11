import SwiftUI

enum SantagoPreviewFixtures {
    @MainActor
    static func model(state: AnalysisState = .ready) -> HikeLibraryModel {
        HikeLibraryModel.preview(state: state)
    }

    @MainActor
    static func emptyModel() -> HikeLibraryModel {
        let model = HikeLibraryModel.preview(state: .empty)
        model.records = []
        model.analysisSummary = summary
        model.expansionSnapshot = StaticSantagoExpansionService(mountains: mountains).makeSnapshot(for: [])
        return model
    }

    @MainActor
    static func updatingModel() -> HikeLibraryModel {
        let model = HikeLibraryModel.preview(state: .ready)
        model.isUpdatingAlbum = true
        model.albumUpdateMessage = "iCloud에서 앨범 미리보기를 불러오는 중이에요"
        model.imageLoadProgress = AnalysisProgressCount(completedCount: 8, totalCount: 64)
        return model
    }

    @MainActor
    static func errorModel() -> HikeLibraryModel {
        let model = HikeLibraryModel.preview(state: .ready)
        model.albumUpdateError = "사진 접근 상태가 바뀌어 새 산행을 가져오지 못했어요."
        return model
    }

    static var mountains: [Mountain] {
        MountainStore.fallbackMountains
    }

    static var mountain: Mountain {
        mountains[0]
    }

    @MainActor
    static var record: HikeRecord {
        model().records[0]
    }

    @MainActor
    static var records: [HikeRecord] {
        model().records
    }

    @MainActor
    static var summary: AnalysisSummary {
        AnalysisSummary(
            totalPhotoCount: 84,
            photosWithoutLocationCount: 12,
            photosWithoutDateCount: 0,
            matchedPhotoCount: 32,
            generatedRecordCount: 3,
            analyzedAt: .now
        )
    }

    @MainActor
    static var snapshot: MountainExpansionSnapshot {
        model().expansionSnapshot
    }

    @MainActor
    static var guide: MountainGuide {
        snapshot.guides[0]
    }

    @MainActor
    static var challenge: PersonalChallenge {
        snapshot.challengeSummary.activeChallenges[0]
    }

    @MainActor
    static var codexEntry: NationalParkCodexEntry {
        snapshot.nationalParkCodex[0]
    }

    @MainActor
    static var characterStamp: CharacterStamp {
        snapshot.characterCollection[0]
    }

    @MainActor
    static var mountainAlbumCollection: MountainAlbumCollection {
        let model = model()
        let mountain = model.records[0].mountain
        let records = model.records.filter { $0.mountain.albumGroupingID == mountain.albumGroupingID }
        return MountainAlbumCollection(mountain: mountain, records: records)
    }

    @ViewBuilder
    static func canvas<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ZStack {
            SantagoTheme.backgroundGradient
                .ignoresSafeArea()

            content()
        }
    }

    @ViewBuilder
    static func scrollCanvas<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                content()
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
    }
}
