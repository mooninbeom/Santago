import SwiftUI

struct MountainAlbumDetailView: View {
    let model: HikeLibraryModel
    let collection: MountainAlbumCollection

    private var sortedRecords: [HikeRecord] {
        collection.records.sorted { $0.startDate > $1.startDate }
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    MountainAlbumHeaderCard(model: model, collection: collection)

                    if let guide = model.guide(for: collection.mountain) {
                        MountainGuidePanel(guide: guide, context: .album)
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: "산행 앨범", subtitle: "최근 기록부터 차곡차곡 모아 보여드려요")

                        ForEach(sortedRecords) { record in
                            NavigationLink(value: AlbumRoute.record(record.id)) {
                                HikeRecordCard(model: model, record: record, emphasis: .regular)
                            }
                            .buttonStyle(.plain)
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
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle(collection.mountain.albumDisplayName)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MountainAlbumHeaderCard: View {
    let model: HikeLibraryModel
    let collection: MountainAlbumCollection

    private var coverRecord: HikeRecord? {
        collection.coverRecord
    }

    var body: some View {
        GeometryReader { proxy in
            headerContent(width: proxy.size.width)
        }
        .frame(height: 248)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(.white.opacity(0.7), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow, radius: 24, y: 14)
    }

    private func headerContent(width: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            PhotoThumbnailView(
                model: model,
                localIdentifier: coverRecord?.coverPhotoID ?? "",
                targetSize: CGSize(width: 960, height: 560)
            )
            .frame(width: width, height: 248)
            .clipped()
            .allowsHitTesting(false)

            LinearGradient(
                colors: [.clear, .black.opacity(0.18), .black.opacity(0.62)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 12) {
                Text(collection.mountain.albumDisplayName)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)

                HStack(spacing: 8) {
                    AlbumChip(icon: "square.stack.3d.up.fill", text: "\(collection.records.count)개 앨범", style: .light)
                    AlbumChip(icon: "photo.on.rectangle", text: "\(collection.photoCount)장", style: .light)
                }
            }
            .padding(22)

        }
        .frame(width: width, height: 248)
    }
}

struct MissingAlbumView: View {
    var body: some View {
        VStack(spacing: 16) {
            MountainIconGlyphView()
                .frame(width: 96, height: 96)

            VStack(spacing: 6) {
                Text("앨범을 다시 불러올게요")
                    .font(.title3.bold())
                    .foregroundStyle(SantagoTheme.ink)

                Text("목록이 업데이트되면서 선택한 기록이 바뀐 것 같아요.")
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
    }
}
