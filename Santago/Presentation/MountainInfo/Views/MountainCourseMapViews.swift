import NMapsMap
import SwiftUI
import UIKit

struct NaverMountainCourseMapView: UIViewRepresentable {
    let course: MountainCourse
    let boundaryOverlay: AlbumMapBoundaryOverlay?
    let contentInset: UIEdgeInsets
    let cameraPadding: UIEdgeInsets

    init(
        course: MountainCourse,
        boundaryOverlay: AlbumMapBoundaryOverlay? = nil,
        contentInset: UIEdgeInsets = UIEdgeInsets(top: 42, left: 18, bottom: 26, right: 18),
        cameraPadding: UIEdgeInsets = UIEdgeInsets(top: 52, left: 26, bottom: 34, right: 26)
    ) {
        self.course = course
        self.boundaryOverlay = boundaryOverlay
        self.contentInset = contentInset
        self.cameraPadding = cameraPadding
    }

    func makeUIView(context: Context) -> NMFMapView {
        let mapView = NMFMapView(frame: .zero)
        context.coordinator.configure(mapView, contentInset: contentInset)
        return mapView
    }

    func updateUIView(_ mapView: NMFMapView, context: Context) {
        context.coordinator.update(
            mapView,
            course: course,
            boundaryOverlay: boundaryOverlay,
            contentInset: contentInset,
            cameraPadding: cameraPadding
        )
    }

    static func dismantleUIView(_ mapView: NMFMapView, coordinator: Coordinator) {
        coordinator.dismantle(from: mapView)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, NMFMapViewLoadDelegate {
        private var courseID: String?
        private var routePath: NMFPath?
        private var waypointMarkers: [NMFMarker] = []
        private var boundaryOverlays: [NMFPolygonOverlay] = []
        private var boundarySignature: String?
        private var pendingCameraFactory: (() -> NMFCameraUpdate)?
        private var cameraRetryGeneration = 0

        func configure(_ mapView: NMFMapView, contentInset: UIEdgeInsets) {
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

        func update(
            _ mapView: NMFMapView,
            course: MountainCourse,
            boundaryOverlay: AlbumMapBoundaryOverlay?,
            contentInset: UIEdgeInsets,
            cameraPadding: UIEdgeInsets
        ) {
            mapView.contentInset = contentInset

            let didUpdateBoundary = updateBoundary(boundaryOverlay, on: mapView)
            guard courseID != course.id || didUpdateBoundary else {
                return
            }

            if courseID != course.id {
                courseID = course.id
                removeCourseOverlays()
                drawRoute(for: course, on: mapView)
                drawWaypoints(for: course, on: mapView)
            }

            fitCourse(course, boundaryOverlay: boundaryOverlay, on: mapView, cameraPadding: cameraPadding)
        }

        func removeCourseOverlays() {
            routePath?.mapView = nil
            routePath = nil
            waypointMarkers.forEach { $0.mapView = nil }
            waypointMarkers.removeAll()
        }

        func dismantle(from mapView: NMFMapView) {
            mapView.removeLoadDelegate(delegate: self)
            pendingCameraFactory = nil
            cameraRetryGeneration += 1
            removeCourseOverlays()
            removeBoundaryOverlays()
        }

        func mapViewDidFinishLoadingMap(_ mapView: NMFMapView) {
            attemptPendingCameraMove(on: mapView, generation: cameraRetryGeneration, retryCount: 0)
        }

        private func drawRoute(for course: MountainCourse, on mapView: NMFMapView) {
            let coordinates = course.mapCoordinates.map(\.naverLatLng)
            guard coordinates.count >= 2, let path = NMFPath(points: coordinates) else {
                return
            }

            path.width = 6
            path.outlineWidth = 2
            path.color = CourseMapPalette.route
            path.outlineColor = CourseMapPalette.routeOutline
            path.globalZIndex = -80_000
            path.mapView = mapView
            routePath = path
        }

        private func drawWaypoints(for course: MountainCourse, on mapView: NMFMapView) {
            let endPointID = course.endPoint?.id

            for (index, waypoint) in course.mapWaypoints.enumerated() {
                let role = CourseWaypointRole(
                    isStart: waypoint.id == course.startPoint.id,
                    isEnd: waypoint.id == endPointID
                )
                let marker = NMFMarker()
                marker.position = waypoint.coordinate.naverLatLng
                marker.anchor = CGPoint(x: 0.5, y: 1.0)
                marker.iconImage = CourseWaypointMarkerImageFactory.overlayImage(role: role)
                marker.captionText = waypoint.name
                marker.captionTextSize = 11
                marker.captionColor = CourseMapPalette.caption
                marker.captionHaloColor = UIColor.white.withAlphaComponent(0.88)
                marker.captionOffset = 2
                marker.isForceShowIcon = true
                marker.globalZIndex = role.isStart || role.isEnd ? 310_000 : 300_000
                marker.zIndex = index
                marker.mapView = mapView
                waypointMarkers.append(marker)
            }
        }

        private func updateBoundary(_ boundaryOverlay: AlbumMapBoundaryOverlay?, on mapView: NMFMapView) -> Bool {
            let nextSignature = boundaryOverlay?.signature
            guard nextSignature != boundarySignature else {
                return false
            }

            removeBoundaryOverlays()
            boundarySignature = nextSignature

            guard let boundaryOverlay else {
                return true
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

            return true
        }

        private func removeBoundaryOverlays() {
            boundaryOverlays.forEach { $0.mapView = nil }
            boundaryOverlays.removeAll()
        }

        private func fitCourse(
            _ course: MountainCourse,
            boundaryOverlay: AlbumMapBoundaryOverlay?,
            on mapView: NMFMapView,
            cameraPadding: UIEdgeInsets
        ) {
            let coordinates = course.mapCoordinates.map(\.naverLatLng)
                + (boundaryOverlay?.coordinatesForFit.map(\.naverLatLng) ?? [])
            guard let firstCoordinate = coordinates.first else {
                return
            }

            moveCameraWhenReady(on: mapView) {
                let cameraUpdate: NMFCameraUpdate
                if coordinates.count == 1 {
                    cameraUpdate = NMFCameraUpdate(scrollTo: firstCoordinate, zoomTo: 14.8)
                } else {
                    let bounds = NMGLatLngBounds(latLngs: coordinates)
                    cameraUpdate = NMFCameraUpdate(
                        fit: bounds,
                        paddingInsets: cameraPadding
                    )
                }

                cameraUpdate.animation = .none
                return cameraUpdate
            }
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
                guard retryCount < 12 else {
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

#if DEBUG
struct NaverMountainBoundaryDebugMapView: UIViewRepresentable {
    let mountain: Mountain
    let boundaryOverlay: AlbumMapBoundaryOverlay

    func makeUIView(context: Context) -> NMFNaverMapView {
        let naverMapView = NMFNaverMapView(frame: .zero)
        context.coordinator.configure(naverMapView)
        return naverMapView
    }

    func updateUIView(_ naverMapView: NMFNaverMapView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.update(naverMapView.mapView)
    }

    static func dismantleUIView(_ naverMapView: NMFNaverMapView, coordinator: Coordinator) {
        coordinator.dismantle(from: naverMapView.mapView)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, NMFMapViewLoadDelegate {
        var parent: NaverMountainBoundaryDebugMapView
        private var renderedSignature: String?
        private var boundaryOverlays: [NMFPolygonOverlay] = []
        private var centerMarker: NMFMarker?
        private var pendingCameraFactory: (() -> NMFCameraUpdate)?
        private var cameraRetryGeneration = 0

        init(parent: NaverMountainBoundaryDebugMapView) {
            self.parent = parent
            super.init()
        }

        func configure(_ naverMapView: NMFNaverMapView) {
            naverMapView.showScaleBar = true

            let mapView = naverMapView.mapView
            NaverMapViewportConstraint.apply(to: mapView)
            mapView.mapType = .basic
            mapView.buildingHeight = 0
            mapView.isZoomGestureEnabled = true
            mapView.isScrollGestureEnabled = true
            mapView.isRotateGestureEnabled = false
            mapView.isTiltGestureEnabled = false
            mapView.animationDuration = 0.28
            mapView.setLayerGroup(NMF_LAYER_GROUP_MOUNTAIN, isEnabled: true)
            mapView.contentInset = UIEdgeInsets(top: 96, left: 20, bottom: 40, right: 20)
            mapView.addLoadDelegate(delegate: self)
        }

        func update(_ mapView: NMFMapView) {
            let nextSignature = "\(parent.mountain.id):\(parent.boundaryOverlay.signature)"
            guard nextSignature != renderedSignature else {
                return
            }

            renderedSignature = nextSignature
            removeOverlays()
            drawBoundary(on: mapView)
            drawCenterMarker(on: mapView)
            fitBoundary(on: mapView)
        }

        func dismantle(from mapView: NMFMapView) {
            mapView.removeLoadDelegate(delegate: self)
            pendingCameraFactory = nil
            cameraRetryGeneration += 1
            removeOverlays()
        }

        func mapViewDidFinishLoadingMap(_ mapView: NMFMapView) {
            attemptPendingCameraMove(on: mapView, generation: cameraRetryGeneration, retryCount: 0)
        }

        private func drawBoundary(on mapView: NMFMapView) {
            for ring in parent.boundaryOverlay.rings {
                guard let coordinates = boundaryCoordinates(from: ring),
                      let polygonOverlay = NMFPolygonOverlay(coordinates) else {
                    continue
                }

                polygonOverlay.fillColor = PhotoMapBoundaryPalette.fillColor(for: parent.boundaryOverlay.sourceKind)
                polygonOverlay.outlineColor = PhotoMapBoundaryPalette.outlineColor(for: parent.boundaryOverlay.sourceKind)
                polygonOverlay.outlineWidth = parent.boundaryOverlay.sourceKind == .radiusFallback ? 1 : 3
                polygonOverlay.outlinePattern = parent.boundaryOverlay.sourceKind == .radiusFallback ? [8, 6] : []
                polygonOverlay.globalZIndex = -90_000
                polygonOverlay.mapView = mapView
                boundaryOverlays.append(polygonOverlay)
            }
        }

        private func drawCenterMarker(on mapView: NMFMapView) {
            let marker = NMFMarker()
            marker.position = parent.mountain.coordinate.naverLatLng
            marker.captionText = parent.mountain.name
            marker.captionTextSize = 13
            marker.captionColor = CourseMapPalette.caption
            marker.captionHaloColor = UIColor.white.withAlphaComponent(0.9)
            marker.captionOffset = 4
            marker.globalZIndex = 300_000
            marker.mapView = mapView
            centerMarker = marker
        }

        private func fitBoundary(on mapView: NMFMapView) {
            let coordinates = parent.boundaryOverlay.coordinatesForFit.map(\.naverLatLng)
                + [parent.mountain.coordinate.naverLatLng]
            guard let firstCoordinate = coordinates.first else {
                return
            }

            moveCameraWhenReady(on: mapView) {
                let cameraUpdate: NMFCameraUpdate
                if coordinates.count == 1 {
                    cameraUpdate = NMFCameraUpdate(scrollTo: firstCoordinate, zoomTo: 13.5)
                } else {
                    let bounds = NMGLatLngBounds(latLngs: coordinates)
                    cameraUpdate = NMFCameraUpdate(
                        fit: bounds,
                        paddingInsets: UIEdgeInsets(top: 124, left: 28, bottom: 72, right: 28)
                    )
                }

                cameraUpdate.animation = .none
                return cameraUpdate
            }
        }

        private func removeOverlays() {
            boundaryOverlays.forEach { $0.mapView = nil }
            boundaryOverlays.removeAll()
            centerMarker?.mapView = nil
            centerMarker = nil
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
                guard retryCount < 20 else {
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

struct NaverMountainBoundaryEditorMapView: UIViewRepresentable {
    let mountain: Mountain
    @Binding var draftRing: [Coordinate]
    @Binding var selectedVertexIndex: Int?
    @Binding var isAddingPoint: Bool
    let onMapTap: (Coordinate) -> Void

    func makeUIView(context: Context) -> NMFNaverMapView {
        let naverMapView = NMFNaverMapView(frame: .zero)
        context.coordinator.configure(naverMapView)
        return naverMapView
    }

    func updateUIView(_ naverMapView: NMFNaverMapView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.update(naverMapView.mapView)
    }

    static func dismantleUIView(_ naverMapView: NMFNaverMapView, coordinator: Coordinator) {
        coordinator.dismantle(from: naverMapView.mapView)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    final class Coordinator: NSObject, NMFMapViewLoadDelegate, NMFMapViewTouchDelegate {
        var parent: NaverMountainBoundaryEditorMapView
        private var mountainID: String?
        private var renderedSignature: String?
        private var boundaryOverlay: NMFPolygonOverlay?
        private var vertexMarkers: [NMFMarker] = []
        private var centerMarker: NMFMarker?
        private var pendingCameraFactory: (() -> NMFCameraUpdate)?
        private var cameraRetryGeneration = 0
        private var didFitInitialCamera = false

        init(parent: NaverMountainBoundaryEditorMapView) {
            self.parent = parent
            super.init()
        }

        func configure(_ naverMapView: NMFNaverMapView) {
            naverMapView.showScaleBar = true

            let mapView = naverMapView.mapView
            NaverMapViewportConstraint.apply(to: mapView)
            mapView.mapType = .basic
            mapView.buildingHeight = 0
            mapView.isZoomGestureEnabled = true
            mapView.isScrollGestureEnabled = true
            mapView.isRotateGestureEnabled = false
            mapView.isTiltGestureEnabled = false
            mapView.animationDuration = 0.18
            mapView.setLayerGroup(NMF_LAYER_GROUP_MOUNTAIN, isEnabled: true)
            mapView.contentInset = UIEdgeInsets(top: 108, left: 20, bottom: 110, right: 20)
            mapView.touchDelegate = self
            mapView.addLoadDelegate(delegate: self)
        }

        func update(_ mapView: NMFMapView) {
            if mountainID != parent.mountain.id {
                mountainID = parent.mountain.id
                renderedSignature = nil
                didFitInitialCamera = false
            }

            let nextSignature = [
                parent.mountain.id,
                parent.draftRing.editorSignature,
                "\(parent.selectedVertexIndex ?? -1)",
                parent.isAddingPoint ? "adding" : "moving"
            ].joined(separator: ":")

            if nextSignature != renderedSignature {
                renderedSignature = nextSignature
                removeOverlays()
                drawBoundary(on: mapView)
                drawVertices(on: mapView)
                drawCenterMarker(on: mapView)
            }

            guard !didFitInitialCamera else {
                return
            }

            fitBoundary(on: mapView)
            didFitInitialCamera = true
        }

        func dismantle(from mapView: NMFMapView) {
            mapView.removeLoadDelegate(delegate: self)
            if mapView.touchDelegate === self {
                mapView.touchDelegate = nil
            }
            pendingCameraFactory = nil
            cameraRetryGeneration += 1
            removeOverlays()
        }

        func mapViewDidFinishLoadingMap(_ mapView: NMFMapView) {
            attemptPendingCameraMove(on: mapView, generation: cameraRetryGeneration, retryCount: 0)
        }

        func mapView(_ mapView: NMFMapView, didTapMap latlng: NMGLatLng, point: CGPoint) {
            let coordinate = Coordinate(latitude: latlng.lat, longitude: latlng.lng)
            DispatchQueue.main.async {
                self.parent.onMapTap(coordinate)
            }
        }

        private func drawBoundary(on mapView: NMFMapView) {
            guard let coordinates = boundaryCoordinates(from: parent.draftRing),
                  let polygonOverlay = NMFPolygonOverlay(coordinates) else {
                return
            }

            polygonOverlay.fillColor = CourseMapPalette.deepGreen.withAlphaComponent(0.18)
            polygonOverlay.outlineColor = parent.isAddingPoint
                ? CourseMapPalette.sage
                : CourseMapPalette.deepGreen
            polygonOverlay.outlineWidth = 4
            polygonOverlay.globalZIndex = -80_000
            polygonOverlay.mapView = mapView
            boundaryOverlay = polygonOverlay
        }

        private func drawVertices(on mapView: NMFMapView) {
            for (index, coordinate) in parent.draftRing.enumerated() {
                let marker = NMFMarker()
                marker.position = coordinate.naverLatLng
                marker.anchor = CGPoint(x: 0.5, y: 0.5)
                marker.iconImage = BoundaryEditorVertexMarkerImageFactory.overlayImage(
                    index: index,
                    isSelected: index == parent.selectedVertexIndex
                )
                marker.captionText = "\(index + 1)"
                marker.captionTextSize = 10
                marker.captionColor = CourseMapPalette.caption
                marker.captionHaloColor = UIColor.white.withAlphaComponent(0.92)
                marker.captionOffset = 2
                marker.isForceShowIcon = true
                marker.isHideCollidedMarkers = false
                marker.isHideCollidedCaptions = false
                marker.globalZIndex = 320_000
                marker.touchHandler = { [weak self] _ in
                    DispatchQueue.main.async {
                        self?.parent.selectedVertexIndex = index
                        self?.parent.isAddingPoint = false
                    }
                    return true
                }
                marker.mapView = mapView
                vertexMarkers.append(marker)
            }
        }

        private func drawCenterMarker(on mapView: NMFMapView) {
            let marker = NMFMarker()
            marker.position = parent.mountain.coordinate.naverLatLng
            marker.captionText = parent.mountain.name
            marker.captionTextSize = 13
            marker.captionColor = CourseMapPalette.caption
            marker.captionHaloColor = UIColor.white.withAlphaComponent(0.9)
            marker.captionOffset = 4
            marker.globalZIndex = 300_000
            marker.mapView = mapView
            centerMarker = marker
        }

        private func fitBoundary(on mapView: NMFMapView) {
            let coordinates = parent.draftRing.map(\.naverLatLng)
                + [parent.mountain.coordinate.naverLatLng]
            guard let firstCoordinate = coordinates.first else {
                return
            }

            moveCameraWhenReady(on: mapView) {
                let cameraUpdate: NMFCameraUpdate
                if coordinates.count == 1 {
                    cameraUpdate = NMFCameraUpdate(scrollTo: firstCoordinate, zoomTo: 13.5)
                } else {
                    let bounds = NMGLatLngBounds(latLngs: coordinates)
                    cameraUpdate = NMFCameraUpdate(
                        fit: bounds,
                        paddingInsets: UIEdgeInsets(top: 132, left: 30, bottom: 132, right: 30)
                    )
                }

                cameraUpdate.animation = .none
                return cameraUpdate
            }
        }

        private func removeOverlays() {
            boundaryOverlay?.mapView = nil
            boundaryOverlay = nil
            vertexMarkers.forEach { $0.mapView = nil }
            vertexMarkers.removeAll()
            centerMarker?.mapView = nil
            centerMarker = nil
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
                guard retryCount < 20 else {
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

private enum BoundaryEditorVertexMarkerImageFactory {
    static func overlayImage(index: Int, isSelected: Bool) -> NMFOverlayImage {
        let identifier = "santago.boundary-editor.vertex.\(isSelected ? "selected" : "default").\(index % 2)"
        return NMFOverlayImage(image: image(isSelected: isSelected), reuseIdentifier: identifier)
    }

    private static func image(isSelected: Bool) -> UIImage {
        let size = CGSize(width: 30, height: 30)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let cgContext = context.cgContext
            let rect = CGRect(x: 4, y: 4, width: 22, height: 22)
            let fillColor = isSelected ? CourseMapPalette.deepGreen : CourseMapPalette.softWhite
            let strokeColor = isSelected ? UIColor.white : CourseMapPalette.deepGreen

            cgContext.setShadow(
                offset: CGSize(width: 0, height: 3),
                blur: 6,
                color: UIColor.black.withAlphaComponent(0.24).cgColor
            )

            let path = UIBezierPath(ovalIn: rect)
            fillColor.setFill()
            path.fill()

            cgContext.setShadow(offset: .zero, blur: 0, color: nil)
            strokeColor.setStroke()
            path.lineWidth = isSelected ? 4 : 2.5
            path.stroke()
        }
    }
}
#endif

struct CourseWaypointRole {
    let isStart: Bool
    let isEnd: Bool
}

enum CourseWaypointMarkerImageFactory {
    static func overlayImage(role: CourseWaypointRole) -> NMFOverlayImage {
        let identifier = "santago.course-waypoint.\(role.isStart ? "start" : role.isEnd ? "end" : "stop")"
        return NMFOverlayImage(image: image(role: role), reuseIdentifier: identifier)
    }

    private static func image(role: CourseWaypointRole) -> UIImage {
        let canvas = CGSize(width: 44, height: 54)
        let renderer = UIGraphicsImageRenderer(size: canvas)
        return renderer.image { context in
            let cgContext = context.cgContext
            let fillColor = role.isStart ? CourseMapPalette.sage : role.isEnd ? CourseMapPalette.deepGreen : CourseMapPalette.softWhite
            let symbolColor = role.isStart || role.isEnd ? UIColor.white : CourseMapPalette.deepGreen
            let circleRect = CGRect(x: 5, y: 2, width: 34, height: 34)

            cgContext.setShadow(
                offset: CGSize(width: 0, height: 4),
                blur: 8,
                color: UIColor.black.withAlphaComponent(0.24).cgColor
            )

            let circlePath = UIBezierPath(ovalIn: circleRect)
            fillColor.setFill()
            circlePath.fill()

            let pointer = UIBezierPath()
            pointer.move(to: CGPoint(x: 14, y: 31))
            pointer.addLine(to: CGPoint(x: 30, y: 31))
            pointer.addLine(to: CGPoint(x: 22, y: 45))
            pointer.close()
            fillColor.setFill()
            pointer.fill()

            cgContext.setShadow(offset: .zero, blur: 0, color: nil)

            let symbolRect = CGRect(x: 13, y: 10, width: 18, height: 18)
            if role.isStart {
                drawStartSymbol(in: symbolRect, color: symbolColor)
            } else if role.isEnd {
                drawEndSymbol(in: symbolRect, color: symbolColor)
            } else {
                drawWaypointSymbol(in: symbolRect, color: symbolColor)
            }
        }
    }

    private static func drawStartSymbol(in rect: CGRect, color: UIColor) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: rect.minX + 4, y: rect.maxY - 2))
        path.addLine(to: CGPoint(x: rect.minX + 8, y: rect.minY + 3))
        path.addLine(to: CGPoint(x: rect.minX + 12, y: rect.maxY - 2))
        path.move(to: CGPoint(x: rect.minX + 2, y: rect.maxY - 2))
        path.addLine(to: CGPoint(x: rect.maxX - 1, y: rect.maxY - 2))
        color.setStroke()
        path.lineWidth = 2.2
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private static func drawEndSymbol(in rect: CGRect, color: UIColor) {
        let pole = UIBezierPath()
        pole.move(to: CGPoint(x: rect.minX + 5, y: rect.minY + 2))
        pole.addLine(to: CGPoint(x: rect.minX + 5, y: rect.maxY - 1))
        color.setStroke()
        pole.lineWidth = 2.2
        pole.lineCapStyle = .round
        pole.stroke()

        let flag = UIBezierPath()
        flag.move(to: CGPoint(x: rect.minX + 6, y: rect.minY + 3))
        flag.addLine(to: CGPoint(x: rect.maxX - 2, y: rect.minY + 5))
        flag.addLine(to: CGPoint(x: rect.minX + 6, y: rect.midY + 1))
        flag.close()
        color.setFill()
        flag.fill()
    }

    private static func drawWaypointSymbol(in rect: CGRect, color: UIColor) {
        let path = UIBezierPath(
            ovalIn: CGRect(x: rect.midX - 4, y: rect.midY - 4, width: 8, height: 8)
        )
        color.setFill()
        path.fill()
    }
}

enum CourseMapPalette {
    static let deepGreen = UIColor(red: 0.18, green: 0.36, blue: 0.27, alpha: 1)
    static let sage = UIColor(red: 0.45, green: 0.62, blue: 0.47, alpha: 1)
    static let softWhite = UIColor(red: 1.0, green: 0.99, blue: 0.96, alpha: 1)
    static let route = UIColor(red: 0.18, green: 0.36, blue: 0.27, alpha: 1)
    static let routeOutline = UIColor.white
    static let caption = UIColor(red: 0.12, green: 0.18, blue: 0.15, alpha: 1)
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

private extension Array where Element == Coordinate {
#if DEBUG
    var editorSignature: String {
        map { coordinate in
            "\(coordinate.latitude):\(coordinate.longitude)"
        }
        .joined(separator: "|")
    }
#endif
}
