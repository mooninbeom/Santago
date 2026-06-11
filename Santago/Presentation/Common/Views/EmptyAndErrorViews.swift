import SwiftUI

struct EmptyRecordsView: View {
    let model: HikeLibraryModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    AlbumHeroView(viewModel: AlbumDashboardViewModel(appViewModel: model))
                    EmptyAlbumStarterPanel(model: model)
                    PreparedMountainSection(title: "산별 컬렉션", subtitle: "사진이 발견되면 이 컬렉션에 자동으로 쌓여요")
                    EmptyAlbumPrivacyPanel(summary: model.analysisSummary)
                }
                .padding(20)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("산타고")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct EmptyAlbumStarterPanel: View {
    let model: HikeLibraryModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 7) {
                Text("아직 담긴 산행이 없어요")
                    .font(.title3.bold())
                    .foregroundStyle(SantagoTheme.ink)

                Text(descriptionText)
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                Task { await model.updateAlbum() }
            } label: {
                Label("앨범 업데이트", systemImage: "arrow.clockwise")
            }
            .buttonStyle(SantagoPrimaryButtonStyle())
            .disabled(model.isUpdatingAlbum)
        }
        .padding(22)
        .santagoCard(cornerRadius: 30)
    }

    private var descriptionText: String {
        if !model.authorizationStatus.allowsRead {
            return "사진 접근을 허용하면 산행 앨범을 만들 수 있어요"
        }

        if model.authorizationStatus == .limited {
            return "선택한 사진 안에서 산행 사진을 찾지 못했어요"
        }

        if model.analysisSummary?.matchedPhotoCount == 0 {
            return "100대 명산 근처에서 찍힌 사진을 찾지 못했어요"
        }

        return "위치 정보가 포함된 사진이 100대 명산 근처에서 발견되면 산행 앨범이 자동으로 만들어져요."
    }
}

struct EmptyAlbumPrivacyPanel: View {
    let summary: AnalysisSummary?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("자동 앨범 기준", systemImage: "slider.horizontal.3")
                .font(.headline)
                .foregroundStyle(SantagoTheme.deepGreen)

            Text("같은 산에서 48시간 안에 찍힌 사진은 하나의 산행으로 묶고, 날짜 차이가 크면 새로운 앨범으로 나눠요.")
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(4)

            if let summary {
                SummaryPill(summary: summary)
            }
        }
        .padding(20)
        .santagoCard(cornerRadius: 26, shadowOpacity: 0.65)
    }
}

struct AnalysisErrorView: View {
    let model: HikeLibraryModel
    let message: String

    var body: some View {
        VStack(spacing: 20) {
            MountainIconGlyphView()
                .frame(width: 116, height: 116)

            VStack(spacing: 8) {
                Text("앨범 업데이트를 마치지 못했어요")
                    .font(.title3.bold())
                    .foregroundStyle(SantagoTheme.ink)
                    .multilineTextAlignment(.center)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            Button {
                Task { await model.updateAlbum() }
            } label: {
                Label("다시 시도", systemImage: "arrow.clockwise")
            }
            .buttonStyle(SantagoPrimaryButtonStyle())
        }
        .padding(28)
        .frame(maxWidth: 360)
        .santagoCard(cornerRadius: 32)
        .padding(24)
    }
}

#Preview("Empty Records View") {
    EmptyRecordsView(model: SantagoPreviewFixtures.emptyModel())
}

#Preview("Empty State Components") {
    SantagoPreviewFixtures.scrollCanvas {
        EmptyAlbumStarterPanel(model: SantagoPreviewFixtures.emptyModel())
        EmptyAlbumPrivacyPanel(summary: SantagoPreviewFixtures.summary)
    }
}

#Preview("Analysis Error View") {
    SantagoPreviewFixtures.canvas {
        AnalysisErrorView(
            model: SantagoPreviewFixtures.errorModel(),
            message: "사진 접근 상태가 바뀌어 새 산행을 가져오지 못했어요."
        )
    }
}
