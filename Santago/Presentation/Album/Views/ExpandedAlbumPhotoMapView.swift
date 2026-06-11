import SwiftUI

struct ExpandedAlbumPhotoMapView: View {
    let model: HikeLibraryModel
    let record: HikeRecord
    let mapItems: [AlbumPhotoMapItem]
    @Binding var selectedItemID: AlbumPhotoMapItem.ID?
    private let boundaryOverlay: AlbumMapBoundaryOverlay
    @Environment(\.dismiss) private var dismiss
    @State private var fitRequest = 0
    @State private var fullScreenPhoto: AlbumPhotoSelection?

    init(
        model: HikeLibraryModel,
        record: HikeRecord,
        mapItems: [AlbumPhotoMapItem],
        selectedItemID: Binding<AlbumPhotoMapItem.ID?>
    ) {
        self.model = model
        self.record = record
        self.mapItems = mapItems
        self._selectedItemID = selectedItemID
        boundaryOverlay = AlbumMapBoundaryOverlay.resolveForAlbum(for: record.mountain)
    }

    private var selectedItem: AlbumPhotoMapItem? {
        guard let selectedItemID else {
            return mapItems.first
        }

        return mapItems.first { $0.id == selectedItemID } ?? mapItems.first
    }

    private var mapAnnotations: [IndexedMapItem] {
        indexedMapItems(mapItems)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            NaverAlbumPhotoMapView(
                mapAnnotations: mapAnnotations,
                selectedItemID: $selectedItemID,
                boundaryOverlay: boundaryOverlay,
                topContentInset: 118,
                bottomContentInset: 270,
                cameraPadding: UIEdgeInsets(top: 44, left: 24, bottom: 28, right: 24),
                fitRequest: fitRequest
            )
            .ignoresSafeArea()

            LinearGradient(
                colors: [.clear, SantagoTheme.cream.opacity(0.78)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            .frame(height: 260)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(edges: .bottom)

            VStack(spacing: 0) {
                expandedMapTopBar
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                Spacer()

                expandedMapBottomPanel
                    .padding(.horizontal, 20)
                    .padding(.bottom, 18)
            }
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .onAppear {
            if selectedItemID == nil {
                selectedItemID = mapItems.first?.id
            }
        }
        .fullScreenCover(item: $fullScreenPhoto) { selectedPhoto in
            AlbumPhotoViewer(
                model: model,
                localIdentifier: selectedPhoto.localIdentifier,
                photoLocalIdentifiers: record.photoLocalIdentifiers,
                albumTitle: record.mountain.albumDisplayName,
                onSelectionChange: focusOnPhoto
            ) {
                fullScreenPhoto = nil
            }
        }
    }

    private var expandedMapTopBar: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)
                    .frame(width: 48, height: 48)
                    .background(SantagoTheme.softWhite.opacity(0.92))
                    .clipShape(Circle())
                    .shadow(color: SantagoTheme.albumShadow, radius: 10, y: 5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("지도 닫기")

            VStack(alignment: .leading, spacing: 2) {
                Text("사진 지도")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.sage)
                Text("\(record.mountain.albumDisplayName) · \(mapItems.count)장")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(SantagoTheme.softWhite.opacity(0.92))
            .clipShape(Capsule())
            .shadow(color: SantagoTheme.albumShadow, radius: 10, y: 5)

            Spacer()

            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    fitRequest += 1
                }
            } label: {
                Image(systemName: "scope")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 48, height: 48)
                    .background(SantagoTheme.softWhite.opacity(0.92))
                    .clipShape(Circle())
                    .shadow(color: SantagoTheme.albumShadow, radius: 10, y: 5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("전체 사진 위치 보기")
        }
    }

    private var expandedMapBottomPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let selectedItem {
                expandedSelectedPhotoRow(item: selectedItem)
            }

            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(Array(mapItems.enumerated()), id: \.element.id) { index, item in
                            Button {
                                handleThumbnailTap(item)
                            } label: {
                                ZStack(alignment: .topLeading) {
                                    PhotoThumbnailView(
                                        model: model,
                                        localIdentifier: item.localIdentifier,
                                        targetSize: CGSize(width: 180, height: 180)
                                    )
                                    .frame(width: 74, height: 74)
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                                    Text("\(index + 1)")
                                        .font(.caption2.weight(.heavy))
                                        .foregroundStyle(.white)
                                        .frame(width: 24, height: 24)
                                        .background(SantagoTheme.deepGreen.opacity(0.88))
                                        .clipShape(Circle())
                                        .padding(6)
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        .stroke(selectedItem?.id == item.id ? SantagoTheme.sage : .white.opacity(0.7), lineWidth: selectedItem?.id == item.id ? 3 : 1)
                                }
                            }
                            .buttonStyle(.plain)
                            .id(item.id)
                            .accessibilityLabel(selectedItem?.id == item.id ? "큰 지도 사진 \(index + 1) 전체화면 보기" : "큰 지도 사진 \(index + 1) 선택")
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .onAppear {
                    scrollThumbnailStrip(proxy, to: selectedItemID, animated: false)
                }
                .onChange(of: selectedItemID) { _, newValue in
                    scrollThumbnailStrip(proxy, to: newValue)
                }
            }
        }
        .padding(18)
        .background(SantagoTheme.softWhite.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow, radius: 18, y: 10)
    }

    private func expandedSelectedPhotoRow(item: AlbumPhotoMapItem) -> some View {
        let index = (mapItems.firstIndex(of: item) ?? 0) + 1

        return Button {
            showPhotoViewer(for: item)
        } label: {
            HStack(spacing: 12) {
                PhotoThumbnailView(
                    model: model,
                    localIdentifier: item.localIdentifier,
                    targetSize: CGSize(width: 180, height: 180)
                )
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text("현재 선택된 사진")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(SantagoTheme.sage)
                    Text("사진 \(index)")
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(SantagoTheme.ink)
                        .lineLimit(1)
                    Text(item.creationDate?.expandedMapDisplayText ?? "촬영 날짜 없음")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SantagoTheme.mutedText)
                }

                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("현재 선택된 사진 \(index) 전체화면 보기")
    }

    private func handleThumbnailTap(_ item: AlbumPhotoMapItem) {
        if selectedItemID == item.id {
            showPhotoViewer(for: item)
        } else {
            focus(on: item)
        }
    }

    private func showPhotoViewer(for item: AlbumPhotoMapItem) {
        fullScreenPhoto = AlbumPhotoSelection(localIdentifier: item.localIdentifier)
    }

    private func focusOnPhoto(localIdentifier: String) {
        guard let item = mapItems.first(where: { $0.localIdentifier == localIdentifier }) else {
            return
        }

        focus(on: item)
    }

    private func focus(on item: AlbumPhotoMapItem) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            selectedItemID = item.id
        }
    }

    private func scrollThumbnailStrip(_ proxy: ScrollViewProxy, to itemID: AlbumPhotoMapItem.ID?, animated: Bool = true) {
        guard let itemID else {
            return
        }

        let scrollAction = {
            proxy.scrollTo(itemID, anchor: .center)
        }

        if animated {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                scrollAction()
            }
        } else {
            DispatchQueue.main.async {
                scrollAction()
            }
        }
    }
}

private extension Date {
    var expandedMapDisplayText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy년 M월 d일 HH:mm"
        return formatter.string(from: self)
    }
}
