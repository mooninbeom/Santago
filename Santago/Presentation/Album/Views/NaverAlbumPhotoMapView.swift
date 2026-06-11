import NMapsMap
import SwiftUI
import UIKit

struct NaverAlbumPhotoMapView: UIViewRepresentable {
    let mapAnnotations: [IndexedMapItem]
    @Binding var selectedItemID: AlbumPhotoMapItem.ID?
    let boundaryOverlay: AlbumMapBoundaryOverlay?
    let topContentInset: CGFloat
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

    final class Coordinator: NSObject, NMFMapViewLoadDelegate {
        var parent: NaverAlbumPhotoMapView
        private var markers: [AlbumPhotoMapItem.ID: NMFMarker] = [:]
        private var markerSignature: [String] = []
        private var boundaryOverlays: [NMFPolygonOverlay] = []
        private var boundarySignature: String?
        private var didFitInitialCamera = false
        private var lastFocusedItemID: AlbumPhotoMapItem.ID?
        private var lastFitRequest = 0
        private var pendingCameraFactory: (() -> NMFCameraUpdate)?
        private var cameraRetryGeneration = 0

        init(parent: NaverAlbumPhotoMapView) {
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
            mapView.addLoadDelegate(delegate: self)
        }

        func update(_ mapView: NMFMapView) {
            mapView.contentInset = contentInset
            updateBoundary(on: mapView)
            let nextSignature = parent.mapAnnotations.map {
                "\($0.item.id):\($0.item.coordinate.latitude):\($0.item.coordinate.longitude)"
            }

            if nextSignature != markerSignature {
                reloadMarkers(on: mapView)
                markerSignature = nextSignature
                didFitInitialCamera = false
                lastFocusedItemID = nil
            }

            updateMarkerSelection()

            if parent.fitRequest != lastFitRequest {
                lastFitRequest = parent.fitRequest
                fitAll(on: mapView, animated: true)
                return
            }

            guard didFitInitialCamera else {
                fitAll(on: mapView, animated: false)
                didFitInitialCamera = true
                lastFocusedItemID = parent.selectedItemID
                lastFitRequest = parent.fitRequest
                return
            }

            guard let selectedItemID = parent.selectedItemID,
                  selectedItemID != lastFocusedItemID,
                  let selectedItem = parent.mapAnnotations.first(where: { $0.item.id == selectedItemID })?.item else {
                return
            }

            focus(on: selectedItem, mapView: mapView, animated: true)
            lastFocusedItemID = selectedItemID
        }

        func removeMarkers() {
            markers.values.forEach { $0.mapView = nil }
            markers.removeAll()
        }

        func dismantle(from mapView: NMFMapView) {
            mapView.removeLoadDelegate(delegate: self)
            pendingCameraFactory = nil
            cameraRetryGeneration += 1
            removeMarkers()
            removeBoundaryOverlays()
        }

        func mapViewDidFinishLoadingMap(_ mapView: NMFMapView) {
            attemptPendingCameraMove(on: mapView, generation: cameraRetryGeneration, retryCount: 0)
        }

        func mapViewDidBecomeLayoutReady(_ mapView: NMFMapView) {
            attemptPendingCameraMove(on: mapView, generation: cameraRetryGeneration, retryCount: 0)
        }

        private var contentInset: UIEdgeInsets {
            UIEdgeInsets(top: parent.topContentInset, left: 24, bottom: bottomContentInset, right: 24)
        }

        private var bottomContentInset: CGFloat {
            parent.bottomContentInset
        }

        private func reloadMarkers(on mapView: NMFMapView) {
            removeMarkers()

            for annotation in parent.mapAnnotations {
                let item = annotation.item
                let number = annotation.index + 1
                let marker = NMFMarker()
                marker.position = item.coordinate.naverLatLng
                marker.anchor = CGPoint(x: 0.5, y: 1.0)
                marker.isForceShowIcon = true
                marker.isHideCollidedMarkers = false
                marker.isHideCollidedCaptions = false
                marker.globalZIndex = 200_000
                marker.zIndex = annotation.index
                marker.touchHandler = { [weak self] _ in
                    DispatchQueue.main.async {
                        self?.parent.selectedItemID = item.id
                    }
                    return true
                }
                marker.iconImage = PhotoMapMarkerImageFactory.overlayImage(number: number, isSelected: false)
                marker.mapView = mapView
                markers[item.id] = marker
            }
        }

        private func updateMarkerSelection() {
            for annotation in parent.mapAnnotations {
                let item = annotation.item
                let number = annotation.index + 1
                let isSelected = parent.selectedItemID == item.id
                guard let marker = markers[item.id] else {
                    continue
                }

                marker.iconImage = PhotoMapMarkerImageFactory.overlayImage(number: number, isSelected: isSelected)
                marker.globalZIndex = isSelected ? 300_000 : 200_000
                marker.zIndex = isSelected ? 10_000 + annotation.index : annotation.index
            }
        }

        private func updateBoundary(on mapView: NMFMapView) {
            let nextSignature = parent.boundaryOverlay?.signature
            guard nextSignature != boundarySignature else {
                return
            }

            removeBoundaryOverlays()
            boundarySignature = nextSignature

            guard let boundaryOverlay = parent.boundaryOverlay else {
                return
            }

            for ring in boundaryOverlay.rings {
                guard let coordinates = boundaryCoordinates(from: ring),
                      let polygonOverlay = NMFPolygonOverlay(coordinates) else {
                    continue
                }

                polygonOverlay.fillColor = PhotoMapBoundaryPalette.fillColor(for: boundaryOverlay.sourceKind)
                polygonOverlay.outlineColor = PhotoMapBoundaryPalette.outlineColor(for: boundaryOverlay.sourceKind)
                polygonOverlay.outlineWidth = boundaryOverlay.sourceKind == .radiusFallback ? 1 : 2
                polygonOverlay.outlinePattern = boundaryOverlay.sourceKind == .radiusFallback ? [8, 6] : []
                polygonOverlay.globalZIndex = -90_000
                polygonOverlay.mapView = mapView
                boundaryOverlays.append(polygonOverlay)
            }
        }

        private func removeBoundaryOverlays() {
            boundaryOverlays.forEach { $0.mapView = nil }
            boundaryOverlays.removeAll()
        }

        private func fitAll(on mapView: NMFMapView, animated: Bool) {
            let coordinates = parent.mapAnnotations.map(\.item.coordinate.naverLatLng)
                + (parent.boundaryOverlay?.coordinatesForFit.map(\.naverLatLng) ?? [])
            guard let firstCoordinate = coordinates.first else {
                return
            }

            moveCameraWhenReady(on: mapView) { [cameraPadding = parent.cameraPadding] in
                let cameraUpdate: NMFCameraUpdate
                if coordinates.count == 1 {
                    cameraUpdate = NMFCameraUpdate(scrollTo: firstCoordinate, zoomTo: 15.6)
                } else {
                    let bounds = NMGLatLngBounds(latLngs: coordinates)
                    cameraUpdate = NMFCameraUpdate(fit: bounds, paddingInsets: cameraPadding)
                }

                cameraUpdate.animation = animated ? .easeOut : .none
                cameraUpdate.animationDuration = animated ? 0.32 : 0
                return cameraUpdate
            }
        }

        private func focus(on item: AlbumPhotoMapItem, mapView: NMFMapView, animated: Bool) {
            let coordinate = item.coordinate.naverLatLng
            moveCameraWhenReady(on: mapView) {
                let cameraUpdate = NMFCameraUpdate(scrollTo: coordinate, zoomTo: 16.3)
                cameraUpdate.animation = animated ? .easeOut : .none
                cameraUpdate.animationDuration = animated ? 0.26 : 0
                return cameraUpdate
            }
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

        private func boundaryCoordinates(from ring: [Coordinate]) -> [NMGLatLng]? {
            var normalizedRing = ring.filter { coordinate in
                (-90...90).contains(coordinate.latitude) && (-180...180).contains(coordinate.longitude)
            }

            guard normalizedRing.count >= 3 else {
                return nil
            }

            if let first = normalizedRing.first,
               let last = normalizedRing.last,
               !first.isSamePosition(as: last) {
                normalizedRing.append(first)
            }

            if signedArea(of: normalizedRing) > 0 {
                normalizedRing.reverse()
            }

            return normalizedRing.map(\.naverLatLng)
        }

        private func signedArea(of ring: [Coordinate]) -> Double {
            guard ring.count >= 3 else {
                return 0
            }

            var area = 0.0
            for index in 0..<ring.count {
                let current = ring[index]
                let next = ring[(index + 1) % ring.count]
                area += current.longitude * next.latitude - next.longitude * current.latitude
            }

            return area / 2
        }
    }
}

final class LayoutAwareNaverMapView: NMFMapView {
    var onLayoutReady: ((NMFMapView) -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()

        guard window != nil, bounds.width > 1, bounds.height > 1 else {
            return
        }

        onLayoutReady?(self)
    }
}

func indexedMapItems(_ items: [AlbumPhotoMapItem]) -> [IndexedMapItem] {
    items.enumerated().map {
        IndexedMapItem(index: $0.offset, item: $0.element)
    }
}

struct IndexedMapItem: Identifiable {
    let index: Int
    let item: AlbumPhotoMapItem

    var id: AlbumPhotoMapItem.ID {
        item.id
    }
}

struct PhotoMapMarker: View {
    let number: Int
    let isSelected: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(isSelected ? SantagoTheme.deepGreen : SantagoTheme.softWhite)
                .frame(width: isSelected ? 42 : 34, height: isSelected ? 42 : 34)
                .shadow(color: SantagoTheme.albumShadow, radius: 8, y: 4)

            Text("\(number)")
                .font(.caption.weight(.heavy))
                .foregroundStyle(isSelected ? .white : SantagoTheme.deepGreen)
                .monospacedDigit()
        }
        .overlay(alignment: .bottom) {
            Image(systemName: "triangle.fill")
                .font(.system(size: 9))
                .foregroundStyle(isSelected ? SantagoTheme.deepGreen : SantagoTheme.softWhite)
                .rotationEffect(.degrees(180))
                .offset(y: 7)
        }
    }
}

enum PhotoMapMarkerImageFactory {
    static func overlayImage(number: Int, isSelected: Bool) -> NMFOverlayImage {
        let identifier = "santago.photo-map-marker.\(number).\(isSelected ? "selected" : "normal")"
        return NMFOverlayImage(image: image(number: number, isSelected: isSelected), reuseIdentifier: identifier)
    }

    private static func image(number: Int, isSelected: Bool) -> UIImage {
        let circleDiameter: CGFloat = isSelected ? 42 : 34
        let triangleHeight: CGFloat = isSelected ? 11 : 9
        let canvas = CGSize(width: isSelected ? 54 : 46, height: circleDiameter + triangleHeight + 10)
        let circleOrigin = CGPoint(x: (canvas.width - circleDiameter) / 2, y: 2)

        let renderer = UIGraphicsImageRenderer(size: canvas)
        return renderer.image { context in
            let cgContext = context.cgContext
            let fillColor = isSelected ? PhotoMapMarkerPalette.deepGreen : PhotoMapMarkerPalette.softWhite
            let textColor = isSelected ? UIColor.white : PhotoMapMarkerPalette.deepGreen

            cgContext.setShadow(
                offset: CGSize(width: 0, height: 3),
                blur: 8,
                color: UIColor.black.withAlphaComponent(0.22).cgColor
            )

            let circleRect = CGRect(origin: circleOrigin, size: CGSize(width: circleDiameter, height: circleDiameter))
            let circlePath = UIBezierPath(ovalIn: circleRect)
            fillColor.setFill()
            circlePath.fill()

            let triangleWidth: CGFloat = isSelected ? 14 : 12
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
                .font: UIFont.systemFont(ofSize: isSelected ? 15 : 13, weight: .heavy),
                .foregroundColor: textColor,
                .paragraphStyle: paragraph
            ]
            let text = NSString(string: "\(number)")
            let textHeight = text.size(withAttributes: attributes).height
            let textRect = CGRect(
                x: circleRect.minX,
                y: circleRect.midY - textHeight / 2 - 0.5,
                width: circleRect.width,
                height: textHeight
            )
            text.draw(in: textRect, withAttributes: attributes)
        }
    }
}

enum PhotoMapMarkerPalette {
    static let deepGreen = UIColor(red: 0.18, green: 0.36, blue: 0.27, alpha: 1)
    static let softWhite = UIColor(red: 1.0, green: 0.99, blue: 0.96, alpha: 1)
}

enum PhotoMapBoundaryPalette {
    static func fillColor(for sourceKind: AlbumMapBoundarySourceKind) -> UIColor {
        switch sourceKind {
        case .mountainBoundary:
            return UIColor(red: 0.27, green: 0.52, blue: 0.39, alpha: 0.16)
        case .nationalParkBoundary:
            return UIColor(red: 0.27, green: 0.52, blue: 0.39, alpha: 0.12)
        case .radiusFallback:
            return UIColor(red: 0.27, green: 0.52, blue: 0.39, alpha: 0.07)
        }
    }

    static func outlineColor(for sourceKind: AlbumMapBoundarySourceKind) -> UIColor {
        switch sourceKind {
        case .mountainBoundary:
            return UIColor(red: 0.14, green: 0.37, blue: 0.26, alpha: 0.72)
        case .nationalParkBoundary:
            return UIColor(red: 0.14, green: 0.37, blue: 0.26, alpha: 0.58)
        case .radiusFallback:
            return UIColor(red: 0.14, green: 0.37, blue: 0.26, alpha: 0.36)
        }
    }
}

enum NaverMapViewportConstraint {
    private static let koreanPeninsulaExtent = NMGLatLngBounds(
        southWest: NMGLatLng(lat: 32.5, lng: 124.0),
        northEast: NMGLatLng(lat: 43.3, lng: 132.8)
    )

    static func apply(to mapView: NMFMapView) {
        mapView.extent = koreanPeninsulaExtent
        mapView.minZoomLevel = max(mapView.minZoomLevel, 6.0)
    }
}

private extension Coordinate {
    var naverLatLng: NMGLatLng {
        NMGLatLng(lat: latitude, lng: longitude)
    }

    func isSamePosition(as other: Coordinate) -> Bool {
        abs(latitude - other.latitude) < 0.0000001
            && abs(longitude - other.longitude) < 0.0000001
    }
}
