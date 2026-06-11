import SwiftUI

struct AlbumPhotoMapSection: View {
    let model: HikeLibraryModel
    let record: HikeRecord
    @State private var mapItems: [AlbumPhotoMapItem] = []
    @State private var selectedItemID: AlbumPhotoMapItem.ID?
    @State private var didLoad = false
    @State private var isShowingExpandedMap = false
    @State private var fitRequest = 0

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
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(
                title: "사진 지도",
                subtitle: subtitle
            )

            if mapItems.isEmpty {
                emptyState
            } else {
                mapCard
                thumbnailStrip
            }
        }
        .task(id: record.id) {
            await loadMapItems()
        }
        .fullScreenCover(isPresented: $isShowingExpandedMap) {
            ExpandedAlbumPhotoMapView(
                model: model,
                record: record,
                mapItems: mapItems,
                selectedItemID: $selectedItemID
            )
        }
    }

    private var subtitle: String {
        if !didLoad {
            return "사진 위치를 불러오는 중이에요"
        }

        if mapItems.isEmpty {
            return "위치 정보가 있는 사진이 없어요"
        }

        return "위치가 남아 있는 사진 \(mapItems.count)장을 지도에 표시했어요"
    }

    private var mapCard: some View {
        ZStack(alignment: .bottomLeading) {
            NaverAlbumPhotoMapView(
                mapAnnotations: mapAnnotations,
                selectedItemID: $selectedItemID,
                boundaryOverlay: nil,
                topContentInset: 28,
                bottomContentInset: 112,
                cameraPadding: UIEdgeInsets(top: 38, left: 18, bottom: 18, right: 18),
                fitRequest: fitRequest
            )
            .frame(height: 244)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

            if let selectedItem {
                SelectedPhotoMapCallout(
                    model: model,
                    item: selectedItem,
                    index: (mapItems.firstIndex(of: selectedItem) ?? 0) + 1
                )
                .padding(12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.7), lineWidth: 1)
        }
        .overlay(alignment: .topTrailing) {
            Button {
                isShowingExpandedMap = true
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 42, height: 42)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
                    .overlay {
                        Circle()
                            .stroke(.white.opacity(0.72), lineWidth: 1)
                    }
                    .shadow(color: SantagoTheme.albumShadow.opacity(0.48), radius: 10, y: 5)
            }
            .buttonStyle(.plain)
            .padding(12)
            .accessibilityLabel("지도 크게 보기")
        }
        .shadow(color: SantagoTheme.albumShadow.opacity(0.78), radius: 18, y: 10)
    }

    private var thumbnailStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Array(mapItems.enumerated()), id: \.element.id) { index, item in
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                                selectedItemID = item.id
                            }
                        } label: {
                            ZStack(alignment: .topLeading) {
                                PhotoThumbnailView(
                                    model: model,
                                    localIdentifier: item.localIdentifier,
                                    targetSize: CGSize(width: 160, height: 160)
                                )
                                .frame(width: 68, height: 68)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                                Text("\(index + 1)")
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(.white)
                                    .frame(width: 22, height: 22)
                                    .background(SantagoTheme.deepGreen.opacity(0.86))
                                    .clipShape(Circle())
                                    .padding(5)
                            }
                            .overlay {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(selectedItem?.id == item.id ? SantagoTheme.sage : .white.opacity(0.68), lineWidth: selectedItem?.id == item.id ? 3 : 1)
                            }
                        }
                        .buttonStyle(.plain)
                        .id(item.id)
                        .accessibilityLabel("지도 사진 \(index + 1)")
                    }
                }
                .padding(.horizontal, 1)
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .onChange(of: selectedItemID) { _, newValue in
                scrollThumbnailStrip(proxy, to: newValue)
            }
        }
    }

    private var emptyState: some View {
        HStack(spacing: 12) {
            Image(systemName: didLoad ? "map" : "location.magnifyingglass")
                .font(.title3.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
                .frame(width: 42, height: 42)
                .background(SantagoTheme.mist)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(didLoad ? "지도에 표시할 위치가 없어요" : "사진 위치를 확인하고 있어요")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)

                Text(didLoad ? "위치 정보가 없는 사진은 지도에서 제외돼요." : "잠시만 기다려 주세요.")
                    .font(.footnote)
                    .foregroundStyle(SantagoTheme.mutedText)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .santagoCard(cornerRadius: 24, shadowOpacity: 0.55)
    }

    private func loadMapItems() async {
        didLoad = false
        let items = await model.photoMapItems(for: record)
        mapItems = items
        selectedItemID = items.first?.id
        didLoad = true
        scheduleEmbeddedMapFit()
    }

    private func scheduleEmbeddedMapFit() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !mapItems.isEmpty else {
                return
            }
            fitRequest += 1
        }
    }

    private func scrollThumbnailStrip(_ proxy: ScrollViewProxy, to itemID: AlbumPhotoMapItem.ID?) {
        guard let itemID else {
            return
        }

        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            proxy.scrollTo(itemID, anchor: .center)
        }
    }
}
