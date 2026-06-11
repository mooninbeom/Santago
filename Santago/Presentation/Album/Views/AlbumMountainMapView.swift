import NMapsMap
import SwiftUI
import UIKit

struct AlbumMountainMapView: View {
    let model: HikeLibraryModel
    let collections: [MountainAlbumCollection]
    @AppStorage("SantagoDidShowMountainMapMarkerCoachMark") private var didShowMountainMapMarkerCoachMark = false
    @State private var selectedMountainID: String?
    @State private var fitRequest = 0
    @State private var isShowingMountainMapMarkerCoachMark = false
    private let alwaysShowsMountainMapMarkerCoachMarkForTesting = false

    private var sortedCollections: [MountainAlbumCollection] {
        collections.sorted { $0.latestDate > $1.latestDate }
    }

    private var mapItems: [MountainAlbumMapItem] {
        sortedCollections.map(MountainAlbumMapItem.init(collection:))
    }

    private var selectedCollection: MountainAlbumCollection? {
        guard let selectedMountainID else {
            return nil
        }

        return sortedCollections.first { $0.id == selectedMountainID }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            NaverAlbumMountainMapView(
                items: mapItems,
                selectedMountainID: $selectedMountainID,
                bottomContentInset: selectedCollection == nil ? 84 : 306,
                cameraPadding: UIEdgeInsets(top: 86, left: 26, bottom: 128, right: 26),
                fitRequest: fitRequest
            )
            .ignoresSafeArea()

            LinearGradient(
                colors: [.clear, SantagoTheme.cream.opacity(selectedCollection == nil ? 0.28 : 0.82)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            .frame(height: selectedCollection == nil ? 130 : 310)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(edges: .bottom)

            if let selectedCollection {
                AlbumMountainMapBottomSheet(
                    model: model,
                    collection: selectedCollection
                ) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        selectedMountainID = nil
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if isShowingMountainMapMarkerCoachMark, !mapItems.isEmpty, selectedCollection == nil {
                AlbumMountainMapMarkerCoachMarkView(
                    onDismiss: dismissMountainMapMarkerCoachMark
                )
                .padding(.horizontal, 20)
                .padding(.bottom, 34)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("산행 지도")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task {
            await presentMountainMapMarkerCoachMarkIfNeeded()
        }
        .onChange(of: isShowingMountainMapMarkerCoachMark) { _, isShowing in
            if !isShowing, !didShowMountainMapMarkerCoachMark, !alwaysShowsMountainMapMarkerCoachMarkForTesting {
                didShowMountainMapMarkerCoachMark = true
            }
        }
        .onChange(of: selectedMountainID) { _, mountainID in
            if mountainID != nil {
                dismissMountainMapMarkerCoachMark()
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    dismissMountainMapMarkerCoachMark()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        selectedMountainID = nil
                        fitRequest += 1
                    }
                } label: {
                    Image(systemName: "scope")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }
                .accessibilityLabel("전체 산행 위치 보기")
            }
        }
    }

    private func dismissMountainMapMarkerCoachMark() {
        if !alwaysShowsMountainMapMarkerCoachMarkForTesting {
            didShowMountainMapMarkerCoachMark = true
        }
        isShowingMountainMapMarkerCoachMark = false
    }

    private func presentMountainMapMarkerCoachMarkIfNeeded() async {
        guard !mapItems.isEmpty,
              selectedCollection == nil,
              alwaysShowsMountainMapMarkerCoachMarkForTesting || !didShowMountainMapMarkerCoachMark else {
            return
        }

        try? await Task.sleep(nanoseconds: 800_000_000)

        guard !Task.isCancelled,
              !mapItems.isEmpty,
              selectedCollection == nil,
              alwaysShowsMountainMapMarkerCoachMarkForTesting || !didShowMountainMapMarkerCoachMark else {
            return
        }

        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
            isShowingMountainMapMarkerCoachMark = true
        }
    }
}

private struct AlbumMountainMapMarkerCoachMarkView: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(SantagoTheme.mist.opacity(0.95))

                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("핀을 눌러 산별 앨범 보기")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(SantagoTheme.ink)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("숫자는 앨범 수예요")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(SantagoTheme.sage)
                    }

                    Text("핀을 누르면 해당 산의 앨범이 아래에 열려요.")
                        .font(.subheadline)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)

                    Button("알겠어요") {
                        onDismiss()
                    }
                    .buttonStyle(SantagoCoachMarkButtonStyle())
                }
            }
            .padding(18)
            .background(SantagoTheme.softWhite.opacity(0.98))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.78), lineWidth: 1)
            }
            .shadow(color: SantagoTheme.albumShadow, radius: 22, y: 12)
        }
        .frame(maxWidth: 360)
        .accessibilityElement(children: .combine)
    }
}

private struct AlbumMountainMapBottomSheet: View {
    let model: HikeLibraryModel
    let collection: MountainAlbumCollection
    let onClose: () -> Void

    private var sortedRecords: [HikeRecord] {
        collection.records.sorted { $0.startDate > $1.startDate }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(collection.mountain.albumDisplayName)
                    .font(.system(.title2, design: .rounded, weight: .heavy))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Text(mountainInfoText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    AlbumChip(icon: "square.stack.3d.up.fill", text: "\(collection.records.count)개 앨범")
                    AlbumChip(icon: "photo.on.rectangle", text: "\(collection.photoCount)장")
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("앨범")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(SantagoTheme.ink)

                    Spacer()

                    NavigationLink(value: AlbumRoute.mountainCollection(collection.id)) {
                        Text("전체 보기")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(SantagoTheme.deepGreen)
                    }
                    .buttonStyle(.plain)
                }

                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(sortedRecords) { record in
                            NavigationLink(value: AlbumRoute.record(record.id)) {
                                AlbumMountainMapRecordCell(model: model, record: record)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 1)
                    .padding(.bottom, 2)
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(18)
        .background(SantagoTheme.softWhite.opacity(0.95))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
        .overlay(alignment: .topTrailing) {
            closeButton
                .offset(x: 8, y: -22)
        }
        .shadow(color: SantagoTheme.albumShadow, radius: 22, y: 12)
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(.caption.weight(.heavy))
                .foregroundStyle(SantagoTheme.ink)
                .frame(width: 38, height: 38)
                .background(SantagoTheme.softWhite.opacity(0.96))
                .clipShape(Circle())
                .overlay {
                    Circle()
                        .stroke(.white.opacity(0.74), lineWidth: 1)
                }
                .shadow(color: SantagoTheme.albumShadow, radius: 10, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("하단 시트 닫기")
    }

    private var mountainInfoText: String {
        var parts: [String] = []

        if collection.mountain.isNationalPark {
            parts.append("국립공원")
        }

        if let regionName = collection.mountain.regionName, !regionName.isEmpty {
            parts.append(regionName)
        }

        if let elevationMeters = collection.mountain.elevationMeters {
            parts.append("\(elevationMeters)m")
        }

        if parts.isEmpty {
            return collection.mountain.address ?? "산행 기록이 남아있는 산이에요"
        }

        return parts.joined(separator: " · ")
    }
}

private struct AlbumMountainMapRecordCell: View {
    let model: HikeLibraryModel
    let record: HikeRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PhotoThumbnailView(
                model: model,
                localIdentifier: record.coverPhotoID,
                targetSize: CGSize(width: 260, height: 180)
            )
            .frame(width: 132, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.74), lineWidth: 1)
            }
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 3) {
                Text(record.dateRangeText)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Text("\(record.photoCount)장")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(SantagoTheme.mutedText)
            }
        }
        .padding(10)
        .frame(width: 154, alignment: .leading)
        .background(.white.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityLabel("\(record.dateRangeText), 사진 \(record.photoCount)장 앨범 보기")
    }
}

private struct MountainAlbumMapItem: Identifiable {
    let id: String
    let mountain: Mountain
    let albumCount: Int
    let photoCount: Int
    let latestDate: Date

    init(collection: MountainAlbumCollection) {
        id = collection.id
        mountain = collection.mountain
        albumCount = collection.records.count
        photoCount = collection.photoCount
        latestDate = collection.latestDate
    }
}

private struct NaverAlbumMountainMapView: UIViewRepresentable {
    let items: [MountainAlbumMapItem]
    @Binding var selectedMountainID: String?
    let bottomContentInset: CGFloat
    let cameraPadding: UIEdgeInsets
    let fitRequest: Int

    func makeUIView(context: Context) -> NMFMapView {
        let coordinator = context.coordinator
        let mapView = LayoutAwareNaverMapView(frame: .zero)
        coordinator.configure(mapView)
        mapView.onLayoutReady = { [weak coordinator] mapView in
            coordinator?.mapViewDidBecomeLayoutReady(mapView)
        }
        return mapView
    }

    func updateUIView(_ mapView: NMFMapView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.update(mapView)
    }

    static func dismantleUIView(_ mapView: NMFMapView, coordinator: Coordinator) {
        (mapView as? LayoutAwareNaverMapView)?.onLayoutReady = nil
        coordinator.dismantle(from: mapView)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, NMFMapViewLoadDelegate, NMFMapViewCameraDelegate, NMFMapViewTouchDelegate {
        var parent: NaverAlbumMountainMapView
        private var markers: [String: NMFMarker] = [:]
        private var itemSignature: [String] = []
        private var displaySignature: [String] = []
        private var didFitInitialCamera = false
        private var lastSelectedMountainID: String?
        private var lastFitRequest = 0
        private var pendingCameraFactory: (() -> NMFCameraUpdate)?
        private var cameraRetryGeneration = 0

        init(parent: NaverAlbumMountainMapView) {
            self.parent = parent
            super.init()
        }

        func configure(_ mapView: NMFMapView) {
            NaverMapViewportConstraint.apply(to: mapView)
            mapView.mapType = .basic
            mapView.buildingHeight = 0
            mapView.isZoomGestureEnabled = true
            mapView.isScrollGestureEnabled = true
            mapView.isRotateGestureEnabled = false
            mapView.isTiltGestureEnabled = false
            mapView.animationDuration = 0.28
            mapView.setLayerGroup(NMF_LAYER_GROUP_MOUNTAIN, isEnabled: true)
            mapView.contentInset = contentInset
            mapView.touchDelegate = self
            mapView.addLoadDelegate(delegate: self)
            mapView.addCameraDelegate(delegate: self)
        }

        func update(_ mapView: NMFMapView) {
            mapView.contentInset = contentInset
            let nextItemSignature = parent.items.map {
                "\($0.id):\($0.mountain.latitude):\($0.mountain.longitude):\($0.albumCount):\($0.photoCount)"
            }

            if nextItemSignature != itemSignature {
                itemSignature = nextItemSignature
                displaySignature = []
                didFitInitialCamera = false
                lastSelectedMountainID = nil
            }

            reloadDisplayMarkersIfNeeded(on: mapView)
            updateMarkerSelection()

            if parent.fitRequest != lastFitRequest {
                lastFitRequest = parent.fitRequest
                fitAll(on: mapView, animated: true)
                return
            }

            guard didFitInitialCamera else {
                fitAll(on: mapView, animated: false)
                didFitInitialCamera = true
                return
            }

            guard let selectedMountainID = parent.selectedMountainID,
                  selectedMountainID != lastSelectedMountainID,
                  let selectedItem = parent.items.first(where: { $0.id == selectedMountainID }) else {
                lastSelectedMountainID = parent.selectedMountainID
                return
            }

            focus(on: selectedItem, mapView: mapView, animated: true)
            lastSelectedMountainID = selectedMountainID
        }

        func dismantle(from mapView: NMFMapView) {
            mapView.removeCameraDelegate(delegate: self)
            mapView.removeLoadDelegate(delegate: self)
            if mapView.touchDelegate === self {
                mapView.touchDelegate = nil
            }
            pendingCameraFactory = nil
            cameraRetryGeneration += 1
            removeMarkers()
        }

        func mapViewDidFinishLoadingMap(_ mapView: NMFMapView) {
            reloadDisplayMarkersIfNeeded(on: mapView)
            attemptPendingCameraMove(on: mapView, generation: cameraRetryGeneration, retryCount: 0)
        }

        func mapViewDidBecomeLayoutReady(_ mapView: NMFMapView) {
            reloadDisplayMarkersIfNeeded(on: mapView)
            attemptPendingCameraMove(on: mapView, generation: cameraRetryGeneration, retryCount: 0)
        }

        func mapViewCameraIdle(_ mapView: NMFMapView) {
            reloadDisplayMarkersIfNeeded(on: mapView)
        }

        func mapView(_ mapView: NMFMapView, cameraDidChangeByReason reason: Int, animated: Bool) {
            reloadDisplayMarkersIfNeeded(on: mapView)
        }

        func mapView(_ mapView: NMFMapView, didTapMap latlng: NMGLatLng, point: CGPoint) {
            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    self.parent.selectedMountainID = nil
                }
            }
        }

        private var contentInset: UIEdgeInsets {
            UIEdgeInsets(top: 84, left: 18, bottom: parent.bottomContentInset, right: 18)
        }

        private func reloadDisplayMarkersIfNeeded(on mapView: NMFMapView) {
            guard mapView.window != nil, mapView.bounds.width > 1, mapView.bounds.height > 1 else {
                return
            }

            let displayMarkers = displayMarkers(on: mapView)
            let nextSignature = displayMarkers.map(\.signature)
            guard nextSignature != displaySignature else {
                return
            }

            displaySignature = nextSignature
            reloadMarkers(displayMarkers, on: mapView)
        }

        private func reloadMarkers(_ displayMarkers: [MountainMapDisplayMarker], on mapView: NMFMapView) {
            removeMarkers()

            for displayMarker in displayMarkers {
                let marker = NMFMarker()
                marker.position = displayMarker.coordinate.naverLatLng
                marker.anchor = CGPoint(x: 0.5, y: 1.0)
                marker.isForceShowIcon = true
                marker.isHideCollidedMarkers = false
                marker.isHideCollidedCaptions = false
                marker.globalZIndex = 230_000
                marker.zIndex = displayMarker.albumCount
                marker.touchHandler = { [weak self, weak mapView] _ in
                    guard let self else {
                        return true
                    }

                    DispatchQueue.main.async {
                        if displayMarker.isCluster, let mapView {
                            self.parent.selectedMountainID = nil
                            self.focus(on: displayMarker, mapView: mapView, animated: true)
                        } else {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                self.parent.selectedMountainID = displayMarker.primaryMountainID
                            }
                        }
                    }

                    return true
                }
                marker.iconImage = MountainMapMarkerImageFactory.overlayImage(
                    count: displayMarker.albumCount,
                    isSelected: !displayMarker.isCluster && parent.selectedMountainID == displayMarker.primaryMountainID,
                    isCluster: displayMarker.isCluster
                )
                marker.mapView = mapView
                markers[displayMarker.id] = marker
            }
        }

        private func removeMarkers() {
            markers.values.forEach { $0.mapView = nil }
            markers.removeAll()
        }

        private func updateMarkerSelection() {
            for (id, marker) in markers {
                let markerParts = id.split(separator: ":")
                guard let prefix = markerParts.first else {
                    continue
                }

                if prefix == "c" {
                    if let countText = markerParts.last,
                       let albumCount = Int(countText) {
                        marker.iconImage = MountainMapMarkerImageFactory.overlayImage(
                            count: albumCount,
                            isSelected: false,
                            isCluster: true
                        )
                    }
                    marker.globalZIndex = 230_000
                    continue
                }

                guard markerParts.count >= 3,
                      let mountainID = markerParts.dropFirst().dropLast().first.map(String.init),
                      let countText = markerParts.last,
                      let albumCount = Int(countText) else {
                    continue
                }

                let isSelected = parent.selectedMountainID == mountainID
                marker.iconImage = MountainMapMarkerImageFactory.overlayImage(
                    count: albumCount,
                    isSelected: isSelected,
                    isCluster: false
                )
                marker.globalZIndex = isSelected ? 320_000 : 230_000
            }
        }

        private func displayMarkers(on mapView: NMFMapView) -> [MountainMapDisplayMarker] {
            let zoom = mapView.cameraPosition.zoom
            let singleMarkers = parent.items.map(MountainMapDisplayMarker.init(item:))

            guard zoom < 12.2, parent.items.count > 1 else {
                return singleMarkers
            }

            let threshold = clusterThreshold(for: zoom)
            var clusters: [MountainMapClusterSeed] = []

            for item in parent.items {
                let point = mapView.projection.point(from: item.mountain.coordinate.naverLatLng)
                guard point.x.isFinite, point.y.isFinite else {
                    clusters.append(MountainMapClusterSeed(items: [item], centerPoint: .zero))
                    continue
                }

                if let index = clusters.firstIndex(where: { $0.centerPoint.distance(to: point) < threshold }) {
                    clusters[index].append(item, point: point)
                } else {
                    clusters.append(MountainMapClusterSeed(items: [item], centerPoint: point))
                }
            }

            return clusters.map { seed in
                if seed.items.count == 1, let item = seed.items.first {
                    return MountainMapDisplayMarker(item: item)
                }

                return MountainMapDisplayMarker(clusterItems: seed.items)
            }
        }

        private func clusterThreshold(for zoom: Double) -> CGFloat {
            if zoom < 8.8 {
                return 92
            }

            if zoom < 10.4 {
                return 76
            }

            return 60
        }

        private func fitAll(on mapView: NMFMapView, animated: Bool) {
            let coordinates = parent.items.map { $0.mountain.coordinate.naverLatLng }
            guard let firstCoordinate = coordinates.first else {
                return
            }

            moveCameraWhenReady(on: mapView) { [cameraPadding = parent.cameraPadding] in
                let cameraUpdate: NMFCameraUpdate
                if coordinates.count == 1 {
                    cameraUpdate = NMFCameraUpdate(scrollTo: firstCoordinate, zoomTo: 11.8)
                } else {
                    let bounds = NMGLatLngBounds(latLngs: coordinates)
                    cameraUpdate = NMFCameraUpdate(fit: bounds, paddingInsets: cameraPadding)
                }

                cameraUpdate.animation = animated ? .easeOut : .none
                cameraUpdate.animationDuration = animated ? 0.34 : 0
                return cameraUpdate
            }
        }

        private func focus(on item: MountainAlbumMapItem, mapView: NMFMapView, animated: Bool) {
            moveCameraWhenReady(on: mapView) {
                let cameraUpdate = NMFCameraUpdate(scrollTo: item.mountain.coordinate.naverLatLng, zoomTo: max(mapView.cameraPosition.zoom, 12.8))
                cameraUpdate.animation = animated ? .easeOut : .none
                cameraUpdate.animationDuration = animated ? 0.28 : 0
                return cameraUpdate
            }
        }

        private func focus(on displayMarker: MountainMapDisplayMarker, mapView: NMFMapView, animated: Bool) {
            let coordinates = displayMarker.mountainCoordinates.map(\.naverLatLng)
            guard coordinates.count > 1 else {
                let cameraUpdate = NMFCameraUpdate(scrollTo: displayMarker.coordinate.naverLatLng, zoomTo: min(mapView.cameraPosition.zoom + 2, 13.2))
                cameraUpdate.animation = animated ? .easeOut : .none
                cameraUpdate.animationDuration = animated ? 0.28 : 0
                mapView.moveCamera(cameraUpdate)
                return
            }

            let bounds = NMGLatLngBounds(latLngs: coordinates)
            let cameraUpdate = NMFCameraUpdate(
                fit: bounds,
                paddingInsets: UIEdgeInsets(top: 96, left: 54, bottom: 180, right: 54)
            )
            cameraUpdate.animation = animated ? .easeOut : .none
            cameraUpdate.animationDuration = animated ? 0.3 : 0
            mapView.moveCamera(cameraUpdate)
        }

        private func moveCameraWhenReady(
            on mapView: NMFMapView,
            cameraFactory: @escaping () -> NMFCameraUpdate
        ) {
            pendingCameraFactory = cameraFactory
            cameraRetryGeneration += 1
            attemptPendingCameraMove(on: mapView, generation: cameraRetryGeneration, retryCount: 0)
        }

        private func attemptPendingCameraMove(on mapView: NMFMapView, generation: Int, retryCount: Int) {
            guard generation == cameraRetryGeneration else {
                return
            }

            guard mapView.loaded, mapView.window != nil, mapView.bounds.width > 1, mapView.bounds.height > 1 else {
                guard retryCount < 40 else {
                    return
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self, weak mapView] in
                    guard let self, let mapView else {
                        return
                    }
                    self.attemptPendingCameraMove(on: mapView, generation: generation, retryCount: retryCount + 1)
                }
                return
            }

            guard let pendingCameraFactory else {
                return
            }

            mapView.moveCamera(pendingCameraFactory())
            self.pendingCameraFactory = nil
        }
    }
}

private struct MountainMapDisplayMarker {
    let id: String
    let coordinate: Coordinate
    let albumCount: Int
    let primaryMountainID: String
    let mountainCoordinates: [Coordinate]
    let isCluster: Bool

    init(item: MountainAlbumMapItem) {
        id = "m:\(item.id):\(item.albumCount)"
        coordinate = item.mountain.coordinate
        albumCount = item.albumCount
        primaryMountainID = item.id
        mountainCoordinates = [item.mountain.coordinate]
        isCluster = false
    }

    init(clusterItems: [MountainAlbumMapItem]) {
        let sortedItems = clusterItems.sorted { $0.id < $1.id }
        let totalAlbumCount = sortedItems.reduce(0) { $0 + $1.albumCount }
        let averageLatitude = sortedItems.reduce(0) { $0 + $1.mountain.latitude } / Double(max(sortedItems.count, 1))
        let averageLongitude = sortedItems.reduce(0) { $0 + $1.mountain.longitude } / Double(max(sortedItems.count, 1))

        id = "c:\(sortedItems.map(\.id).joined(separator: ",")):\(totalAlbumCount)"
        coordinate = Coordinate(latitude: averageLatitude, longitude: averageLongitude)
        albumCount = totalAlbumCount
        primaryMountainID = sortedItems.first?.id ?? id
        mountainCoordinates = sortedItems.map(\.mountain.coordinate)
        isCluster = true
    }

    var signature: String {
        "\(id):\(coordinate.latitude):\(coordinate.longitude)"
    }
}

private struct MountainMapClusterSeed {
    var items: [MountainAlbumMapItem]
    var centerPoint: CGPoint

    mutating func append(_ item: MountainAlbumMapItem, point: CGPoint) {
        let nextCount = CGFloat(items.count + 1)
        centerPoint = CGPoint(
            x: (centerPoint.x * CGFloat(items.count) + point.x) / nextCount,
            y: (centerPoint.y * CGFloat(items.count) + point.y) / nextCount
        )
        items.append(item)
    }
}

private enum MountainMapMarkerImageFactory {
    static func overlayImage(count: Int, isSelected: Bool, isCluster: Bool) -> NMFOverlayImage {
        let identifier = "santago.mountain-map-marker.\(count).\(isSelected ? "selected" : "normal").\(isCluster ? "cluster" : "single")"
        return NMFOverlayImage(
            image: image(count: count, isSelected: isSelected, isCluster: isCluster),
            reuseIdentifier: identifier
        )
    }

    private static func image(count: Int, isSelected: Bool, isCluster: Bool) -> UIImage {
        let text = count > 99 ? "99+" : "\(count)"
        let drawsSelected = isSelected && !isCluster
        let circleDiameter: CGFloat = drawsSelected ? 50 : 42
        let triangleHeight: CGFloat = 11
        let canvas = CGSize(width: circleDiameter + 14, height: circleDiameter + triangleHeight + 10)
        let circleOrigin = CGPoint(x: (canvas.width - circleDiameter) / 2, y: 2)

        let renderer = UIGraphicsImageRenderer(size: canvas)
        return renderer.image { context in
            let cgContext = context.cgContext
            let fillColor: UIColor
            let textColor: UIColor

            if drawsSelected {
                fillColor = MountainMapMarkerPalette.deepGreen
                textColor = .white
            } else {
                fillColor = MountainMapMarkerPalette.softWhite
                textColor = MountainMapMarkerPalette.deepGreen
            }

            cgContext.setShadow(
                offset: CGSize(width: 0, height: 4),
                blur: 10,
                color: UIColor.black.withAlphaComponent(drawsSelected ? 0.24 : 0.18).cgColor
            )

            let circleRect = CGRect(origin: circleOrigin, size: CGSize(width: circleDiameter, height: circleDiameter))
            let circlePath = UIBezierPath(ovalIn: circleRect)
            fillColor.setFill()
            circlePath.fill()

            let triangleWidth: CGFloat = 14
            let triangleTopY = circleRect.maxY - 2
            let trianglePath = UIBezierPath()
            trianglePath.move(to: CGPoint(x: canvas.width / 2 - triangleWidth / 2, y: triangleTopY))
            trianglePath.addLine(to: CGPoint(x: canvas.width / 2 + triangleWidth / 2, y: triangleTopY))
            trianglePath.addLine(to: CGPoint(x: canvas.width / 2, y: triangleTopY + triangleHeight))
            trianglePath.close()
            fillColor.setFill()
            trianglePath.fill()

            cgContext.setShadow(offset: .zero, blur: 0, color: nil)

            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: text.count > 2 ? 14 : 16, weight: .heavy),
                .foregroundColor: textColor,
                .paragraphStyle: paragraph
            ]
            let attributedText = NSString(string: text)
            let textHeight = attributedText.size(withAttributes: attributes).height
            let textRect = CGRect(
                x: circleRect.minX,
                y: circleRect.midY - textHeight / 2 - 0.5,
                width: circleRect.width,
                height: textHeight
            )
            attributedText.draw(in: textRect, withAttributes: attributes)
        }
    }
}

private enum MountainMapMarkerPalette {
    static let deepGreen = UIColor(red: 0.18, green: 0.36, blue: 0.27, alpha: 1)
    static let softWhite = UIColor(red: 1.0, green: 0.99, blue: 0.96, alpha: 1)
}

private extension Coordinate {
    var naverLatLng: NMGLatLng {
        NMGLatLng(lat: latitude, lng: longitude)
    }
}

private extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat {
        hypot(x - other.x, y - other.y)
    }
}
