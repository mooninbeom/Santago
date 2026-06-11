import SwiftUI

struct HikeRecordDetailView: View {
    let model: HikeLibraryModel
    let record: HikeRecord
    @Environment(\.dismiss) private var dismiss
    @AppStorage("SantagoDidShowAlbumExportCoachMark") private var didShowAlbumExportCoachMark = false
    @State private var viewModel: HikeRecordDetailViewModel
    @State private var isShowingExportCoachMark = false
    private let alwaysShowsExportCoachMarkForTesting = false
    

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    init(model: HikeLibraryModel, record: HikeRecord) {
        self.model = model
        self.record = record
        _viewModel = State(initialValue: HikeRecordDetailViewModel(appViewModel: model, record: record))
    }

    var body: some View {
        ZStack {
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        DetailCoverView(model: model, record: record)

                        DetailMetricsRow(record: record)

                        AlbumPhotoMapSection(model: model, record: record)

                        if let guide = viewModel.guide() {
                            MountainGuidePanel(guide: guide, context: .album)
                        }

                        VStack(alignment: .leading, spacing: 14) {
                            SectionHeader(title: "앨범 사진", subtitle: "\(record.photoCount)장의 사진을 촬영 순서로 모았어요")

                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(record.photoLocalIdentifiers, id: \.self) { identifier in
                                    Button {
                                        viewModel.selectPhoto(localIdentifier: identifier)
                                    } label: {
                                        PhotoThumbnailView(
                                            model: model,
                                            localIdentifier: identifier,
                                            targetSize: CGSize(width: 320, height: 320)
                                        )
                                        .aspectRatio(1, contentMode: .fit)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .stroke(.white.opacity(0.65), lineWidth: 1)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("앨범 사진 보기")
                                }
                            }
                        }
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 48)
                    .frame(width: max(0, proxy.size.width - 40), alignment: .leading)
                    .padding(.horizontal, 20)
                }
                .scrollIndicators(.hidden)
            }
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle(record.mountain.albumDisplayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if viewModel.isExporting {
                    ProgressView()
                        .controlSize(.small)
                }

                Button(action: requestAlbumExport) {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(viewModel.isExporting)
                .accessibilityLabel("사진 앱 앨범으로 내보내기")
                .popover(
                    isPresented: $isShowingExportCoachMark,
                    attachmentAnchor: .point(.bottom),
                    arrowEdge: .top
                ) {
                    AlbumExportCoachMarkView(
                        albumTitle: record.photoAlbumExportTitle,
                        onExport: requestAlbumExport,
                        onDismiss: dismissExportCoachMark
                    )
                    .presentationCompactAdaptation(.popover)
                }

                Menu {
                    Button(action: requestAlbumExport) {
                        Label("사진 앱 앨범으로 내보내기", systemImage: "photo.stack")
                    }
                    .disabled(viewModel.isExporting)

                    Button(role: .destructive) {
                        viewModel.isShowingDeleteConfirmation = true
                    } label: {
                        Label {
                            Text("앨범 보관")
                        } icon: {
                            Image(systemName: "archivebox")
                                .foregroundStyle(.red)
                        }
                    }
                    .tint(.red)
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("앨범 관리")
            }
        }
        .fullScreenCover(item: $viewModel.selectedPhoto) { selectedPhoto in
            AlbumPhotoViewer(
                model: model,
                localIdentifier: selectedPhoto.localIdentifier,
                photoLocalIdentifiers: record.photoLocalIdentifiers,
                albumTitle: record.mountain.albumDisplayName
            ) {
                viewModel.dismissPhotoViewer()
            }
        }
        .confirmationDialog(
            "사진 앱에 산행 앨범을 받을까요?",
            isPresented: $viewModel.isShowingExportConfirmation,
            titleVisibility: .visible
        ) {
            Button(viewModel.exportConfirmationActionTitle) {
                viewModel.exportAlbum()
            }
            .disabled(viewModel.isExporting)

            Button("취소", role: .cancel) {}
        } message: {
            Text(viewModel.exportConfirmationMessage)
        }
        .confirmationDialog(
            "이 산행 앨범을 보관할까요?",
            isPresented: $viewModel.isShowingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("보관하기", role: .destructive) {
                if viewModel.moveAlbumToTrash() {
                    dismiss()
                }
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("사진 원본은 삭제되지 않고, 내 정보의 보관한 앨범에서 다시 복원할 수 있어요.")
        }
        .alert(item: $viewModel.alert) { alert in
            Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("확인"))
            )
        }
        .task {
            await presentExportCoachMarkIfNeeded()
        }
        .onChange(of: isShowingExportCoachMark) { _, isShowing in
            if !isShowing, !didShowAlbumExportCoachMark, !alwaysShowsExportCoachMarkForTesting {
                didShowAlbumExportCoachMark = true
            }
        }
    }

    private func requestAlbumExport() {
        let shouldWaitForCoachMarkDismissal = isShowingExportCoachMark
        dismissExportCoachMark()

        guard shouldWaitForCoachMarkDismissal else {
            viewModel.requestAlbumExport()
            return
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !viewModel.isExporting else {
                return
            }

            viewModel.requestAlbumExport()
        }
    }

    private func dismissExportCoachMark() {
        if !alwaysShowsExportCoachMarkForTesting {
            didShowAlbumExportCoachMark = true
        }
        isShowingExportCoachMark = false
    }

    private func presentExportCoachMarkIfNeeded() async {
        guard alwaysShowsExportCoachMarkForTesting || !didShowAlbumExportCoachMark else {
            return
        }

        try? await Task.sleep(nanoseconds: 650_000_000)

        guard !Task.isCancelled,
              (alwaysShowsExportCoachMarkForTesting || !didShowAlbumExportCoachMark),
              !viewModel.isExporting else {
            return
        }

        isShowingExportCoachMark = true
    }
}

struct AlbumPhotoSelection: Identifiable {
    let localIdentifier: String

    var id: String {
        localIdentifier
    }
}

struct AlbumDetailAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String

    init(title: String, message: String) {
        self.title = title
        self.message = message
    }

    init(outcome: PhotoAlbumExportOutcome) {
        switch outcome {
        case .created(let albumTitle, let addedCount):
            title = "사진 앱 앨범을 만들었어요"
            message = "\(albumTitle)에 \(addedCount)장의 사진을 추가했어요."
        case .updated(let albumTitle, let addedCount):
            title = "사진 앱 앨범을 업데이트했어요"
            message = "\(albumTitle)에 새 사진 \(addedCount)장을 더했어요."
        case .alreadyUpToDate(let albumTitle):
            title = "이미 추가된 앨범이에요"
            message = "\(albumTitle)에 새로 더할 사진이 없어요."
        }
    }
}

struct AlbumExportCoachMarkView: View {
    let albumTitle: String
    let onExport: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(SantagoTheme.mist.opacity(0.95))

                    Image(systemName: "photo.stack")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 4) {
                    Text("사진 앱 앨범으로 저장")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(SantagoTheme.ink)

                    Text("새 산행을 정리하는 빠른 방법")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SantagoTheme.sage)
                }
            }

            Text("현재 산행 사진을 사진 앱의 ‘\(albumTitle)’ 앨범으로 저장해요. 원본은 그대로 유지돼요.")
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button("나중에") {
                    onDismiss()
                }
                .buttonStyle(SantagoCoachMarkButtonStyle(variant: .secondary))

                Button {
                    onExport()
                } label: {
                    Label("내보내기", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(SantagoCoachMarkButtonStyle())
            }
        }
        .padding(18)
        .frame(width: 310, alignment: .leading)
        .background(SantagoTheme.softWhite.opacity(0.98))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.78), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}


struct DetailCoverView: View {
    let model: HikeLibraryModel
    let record: HikeRecord
    private let height: CGFloat = 330

    var body: some View {
        GeometryReader { proxy in
            coverContent(width: proxy.size.width)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.7), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow, radius: 24, y: 14)
    }

    private func coverContent(width: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            PhotoThumbnailView(
                model: model,
                localIdentifier: record.coverPhotoID,
                targetSize: CGSize(width: 960, height: 640)
            )
            .frame(width: width, height: height)
            .clipped()

            LinearGradient(
                colors: [.clear, .black.opacity(0.18), .black.opacity(0.68)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 12) {
                Text(record.mountain.albumDisplayName)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)

                Text(record.dateRangeText)
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.88))
            }
            .padding(22)
        }
        .frame(width: width, height: height)
    }
}

struct DetailMetricsRow: View {
    let record: HikeRecord

    var body: some View {
        HStack(spacing: 10) {
            DetailMetric(icon: "photo.on.rectangle", title: "사진", value: "\(record.photoCount)장")
            DetailMetric(icon: "calendar", title: "기간", value: record.tripLengthText)
        }
    }
}

struct DetailMetric: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
            Text(value)
                .font(.headline)
                .foregroundStyle(SantagoTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(SantagoTheme.softWhite.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
