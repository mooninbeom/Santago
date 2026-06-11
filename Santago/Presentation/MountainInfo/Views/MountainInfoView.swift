import SwiftUI
import UIKit

struct MountainInfoView: View {
    let model: HikeLibraryModel
    @State private var viewModel: MountainInfoHomeViewModel
    @State private var navigationPath: [String] = []
    @FocusState private var isSearchFocused: Bool
    
    @Namespace private var namespace

    init(model: HikeLibraryModel) {
        self.model = model
        _viewModel = State(initialValue: MountainInfoHomeViewModel(appViewModel: model))
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if !viewModel.isSearchActive {
                        MountainInfoHeroCard(snapshot: viewModel.snapshot)
                    }
                    
                    MountainSearchBar(
                        text: $viewModel.searchText,
                        isFocused: $isSearchFocused,
                        isActive: viewModel.isSearchActive,
                        onBegin: beginSearch,
                        onCancel: cancelSearch,
                        onClear: viewModel.clearSearchText
                    )
                    
                    if viewModel.isSearchActive {
                        MountainSearchModeContent(
                            viewModel: viewModel,
                            onSelect: openSearchGuide
                        )
                    } else {
                        FeaturedMountainCarousel(guides: viewModel.guides)
                        CourseReadyMountainSection(guides: viewModel.guides)
                        NationalParkRecommendationSection(guides: viewModel.guides)
                        MountainGuideDirectorySection(guides: viewModel.guides)
                        MountainInfoFootnoteCard()
                    }
                }
                .padding(20)
                .padding(.bottom, 34)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("산 정보")
            .navigationBarTitleDisplayMode(.inline)
#if DEBUG
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        MountainBoundaryDebugListView(mountains: viewModel.guides.map(\.mountain))
                    } label: {
                        Image(systemName: "map")
                    }
                    .accessibilityLabel("산 바운더리 확인")
                }
            }
#endif
            .navigationDestination(for: String.self) { guideID in
                if let guide = viewModel.guide(withID: guideID) {
                    MountainGuideDetailView(guide: guide)
                } else {
                    EmptyCourseCard()
                }
            }
            .animation(.spring(response: 0.42, dampingFraction: 0.88), value: viewModel.isSearchActive)
            .animation(.easeInOut(duration: 0.18), value: viewModel.searchText)
            .onChange(of: isSearchFocused) { _, isFocused in
                if isFocused {
                    beginSearch()
                }
            }
        }
    }
    
    private func beginSearch() {
        viewModel.beginSearch()
    }

    private func cancelSearch() {
        isSearchFocused = false
        viewModel.endSearch()
    }

    private func openSearchGuide(_ guide: MountainGuide) {
        isSearchFocused = false
        viewModel.selectGuide(guide)
        navigationPath.append(guide.id)
    }
}

#if DEBUG
struct MountainBoundaryDebugListView: View {
    let mountains: [Mountain]
    private let mountainBoundaries: [MountainBoundary]
    private let nationalParkBoundaries: [NationalParkBoundary]
    @State private var selectedMountain: Mountain?

    init(
        mountains: [Mountain] = MountainStore.load(),
        mountainBoundaries: [MountainBoundary] = MountainBoundaryStore.load(),
        nationalParkBoundaries: [NationalParkBoundary] = NationalParkBoundaryStore.load()
    ) {
        self.mountains = mountains
        self.mountainBoundaries = mountainBoundaries
        self.nationalParkBoundaries = nationalParkBoundaries
    }

    private var sections: [MountainBoundaryDebugSection] {
        let sortedMountains = mountains
            .filter(\.isBlackYak100PlusBoundaryDebugTarget)
            .sorted {
                $0.boundaryDebugDisplayName.localizedStandardCompare($1.boundaryDebugDisplayName) == .orderedAscending
            }
        let groupedMountains = Dictionary(grouping: sortedMountains) {
            String($0.boundaryDebugDisplayName.prefix(1))
        }

        return groupedMountains.keys
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { key in
                MountainBoundaryDebugSection(id: key, mountains: groupedMountains[key] ?? [])
            }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18, pinnedViews: [.sectionHeaders]) {
                ForEach(sections) { section in
                    Section {
                        VStack(spacing: 10) {
                            ForEach(section.mountains) { mountain in
                                MountainBoundaryDebugRow(
                                    mountain: mountain,
                                    sourceKind: boundaryOverlay(for: mountain).sourceKind
                                ) {
                                    selectedMountain = mountain
                                }
                            }
                        }
                    } header: {
                        MountainBoundaryDebugSectionHeader(title: section.id)
                    }
                }
            }
            .padding(20)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Boundary 확인")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $selectedMountain) { mountain in
            MountainBoundaryDebugFullScreenMapView(
                mountain: mountain,
                boundaryOverlay: boundaryOverlay(for: mountain)
            )
        }
    }

    private func boundaryOverlay(for mountain: Mountain) -> AlbumMapBoundaryOverlay {
        AlbumMapBoundaryOverlay.resolve(
            for: mountain,
            mountainBoundaries: mountainBoundaries,
            nationalParkBoundaries: nationalParkBoundaries
        )
    }
}

private struct MountainBoundaryDebugSection: Identifiable {
    let id: String
    let mountains: [Mountain]
}

private struct MountainBoundaryDebugSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.caption.weight(.heavy))
            .foregroundStyle(SantagoTheme.deepGreen)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(SantagoTheme.softWhite.opacity(0.96))
            .clipShape(Capsule())
            .shadow(color: SantagoTheme.albumShadow, radius: 8, y: 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 2)
    }
}

private struct MountainBoundaryDebugRow: View {
    let mountain: Mountain
    let sourceKind: AlbumMapBoundarySourceKind
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 14) {
                MountainCharacterView(mountain: mountain)
                    .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(mountain.boundaryDebugDisplayName)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(SantagoTheme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)

                        BoundarySourceBadge(sourceKind: sourceKind)
                    }

                    Text(mountain.boundaryDebugSubtitle)
                        .font(.caption)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: "map.fill")
                    .font(.callout.weight(.bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 34, height: 34)
                    .background(SantagoTheme.mist.opacity(0.86))
                    .clipShape(Circle())
            }
            .padding(14)
            .background(SantagoTheme.softWhite.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.7), lineWidth: 1)
            }
            .shadow(color: SantagoTheme.albumShadow.opacity(0.72), radius: 12, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(mountain.boundaryDebugDisplayName) 바운더리 보기")
    }
}

private struct BoundarySourceBadge: View {
    let sourceKind: AlbumMapBoundarySourceKind

    var body: some View {
        Text(sourceKind.boundaryDebugTitle)
            .font(.caption2.weight(.heavy))
            .foregroundStyle(sourceKind.boundaryDebugTint)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(sourceKind.boundaryDebugTint.opacity(0.12))
            .clipShape(Capsule())
    }
}

struct MountainBoundaryDebugFullScreenMapView: View {
    let mountain: Mountain
    let boundaryOverlay: AlbumMapBoundaryOverlay
    @Environment(\.dismiss) private var dismiss
    @State private var isEditorPresented = false

    var body: some View {
        ZStack(alignment: .top) {
            NaverMountainBoundaryDebugMapView(
                mountain: mountain,
                boundaryOverlay: boundaryOverlay
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(SantagoTheme.ink)
                            .frame(width: 48, height: 48)
                            .background(SantagoTheme.softWhite.opacity(0.94))
                            .clipShape(Circle())
                            .shadow(color: SantagoTheme.albumShadow, radius: 10, y: 5)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("지도 닫기")

                    VStack(alignment: .leading, spacing: 4) {
                        Text(mountain.boundaryDebugDisplayName)
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(SantagoTheme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)

                        Text(boundaryOverlay.sourceKind.boundaryDebugTitle)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(SantagoTheme.sage)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(SantagoTheme.softWhite.opacity(0.94))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: SantagoTheme.albumShadow, radius: 10, y: 5)

                    Spacer(minLength: 0)

                    Button {
                        isEditorPresented = true
                    } label: {
                        Image(systemName: "pencil.and.outline")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(SantagoTheme.deepGreen)
                            .frame(width: 48, height: 48)
                            .background(SantagoTheme.softWhite.opacity(0.94))
                            .clipShape(Circle())
                            .shadow(color: SantagoTheme.albumShadow, radius: 10, y: 5)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("바운더리 편집")
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                Spacer(minLength: 0)
            }
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .fullScreenCover(isPresented: $isEditorPresented) {
            MountainBoundaryEditorView(
                mountain: mountain,
                boundaryOverlay: boundaryOverlay
            )
        }
    }
}

private struct MountainBoundaryEditorView: View {
    let mountain: Mountain
    let boundaryOverlay: AlbumMapBoundaryOverlay
    private let initialRing: [Coordinate]
    @Environment(\.dismiss) private var dismiss
    @State private var draftRing: [Coordinate]
    @State private var selectedVertexIndex: Int?
    @State private var history: [[Coordinate]] = []
    @State private var isAddingPoint = false
    @State private var isExportPresented = false
    @State private var didCopyExport = false

    init(mountain: Mountain, boundaryOverlay: AlbumMapBoundaryOverlay) {
        self.mountain = mountain
        self.boundaryOverlay = boundaryOverlay
        let initialRing = boundaryOverlay.rings.first ?? []
        self.initialRing = initialRing
        _draftRing = State(initialValue: initialRing)
        _selectedVertexIndex = State(initialValue: initialRing.indices.first)
    }

    var body: some View {
        ZStack(alignment: .top) {
            NaverMountainBoundaryEditorMapView(
                mountain: mountain,
                draftRing: $draftRing,
                selectedVertexIndex: $selectedVertexIndex,
                isAddingPoint: $isAddingPoint,
                onMapTap: handleMapTap
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                editorTopBar
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                Spacer(minLength: 0)

                editorToolbar
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)
            }
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .sheet(isPresented: $isExportPresented) {
            MountainBoundaryExportSheet(
                payload: exportPayload,
                didCopyExport: didCopyExport,
                onCopy: copyExportPayload
            )
            .presentationDetents([.medium, .large])
        }
    }

    private var editorTopBar: some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)
                    .frame(width: 48, height: 48)
                    .background(SantagoTheme.softWhite.opacity(0.94))
                    .clipShape(Circle())
                    .shadow(color: SantagoTheme.albumShadow, radius: 10, y: 5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("편집 닫기")

            VStack(alignment: .leading, spacing: 4) {
                Text(mountain.boundaryDebugDisplayName)
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Text(editorStatusText)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.sage)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(SantagoTheme.softWhite.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: SantagoTheme.albumShadow, radius: 10, y: 5)

            Spacer(minLength: 0)

            BoundaryEditorIconButton(
                systemName: "arrow.uturn.backward",
                accessibilityLabel: "되돌리기",
                isDisabled: history.isEmpty,
                action: undo
            )

            BoundaryEditorIconButton(
                systemName: "square.and.arrow.up",
                accessibilityLabel: "JSON 내보내기",
                action: {
                    didCopyExport = false
                    isExportPresented = true
                }
            )
        }
    }

    private var editorToolbar: some View {
        HStack(spacing: 10) {
            BoundaryEditorToolButton(
                systemName: isAddingPoint ? "plus.circle.fill" : "plus.circle",
                title: "추가",
                isActive: isAddingPoint,
                action: {
                    isAddingPoint.toggle()
                }
            )

            BoundaryEditorToolButton(
                systemName: "location.fill",
                title: selectedVertexText,
                isActive: selectedVertexIndex != nil && !isAddingPoint,
                action: {
                    isAddingPoint = false
                }
            )

            BoundaryEditorToolButton(
                systemName: "trash",
                title: "삭제",
                isDisabled: selectedVertexIndex == nil || draftRing.count <= 3,
                action: deleteSelectedVertex
            )

            BoundaryEditorToolButton(
                systemName: "arrow.counterclockwise",
                title: "초기",
                isDisabled: draftRing == initialRing,
                action: resetDraft
            )
        }
        .padding(10)
        .background(SantagoTheme.softWhite.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: SantagoTheme.albumShadow, radius: 12, y: 6)
    }

    private var editorStatusText: String {
        let vertexText = "점 \(draftRing.count)"
        guard let selectedVertexIndex else {
            return vertexText
        }

        return "\(vertexText) · 선택 \(selectedVertexIndex + 1)"
    }

    private var selectedVertexText: String {
        guard let selectedVertexIndex else {
            return "선택"
        }

        return "\(selectedVertexIndex + 1)"
    }

    private func handleMapTap(_ coordinate: Coordinate) {
        guard isValidCoordinate(coordinate) else {
            return
        }

        if isAddingPoint {
            insertVertex(at: coordinate)
            return
        }

        guard let selectedVertexIndex,
              draftRing.indices.contains(selectedVertexIndex) else {
            return
        }

        pushHistory()
        draftRing[selectedVertexIndex] = coordinate
    }

    private func insertVertex(at coordinate: Coordinate) {
        pushHistory()
        if let selectedVertexIndex,
           draftRing.indices.contains(selectedVertexIndex) {
            let insertionIndex = min(selectedVertexIndex + 1, draftRing.count)
            draftRing.insert(coordinate, at: insertionIndex)
            self.selectedVertexIndex = insertionIndex
        } else {
            draftRing.append(coordinate)
            selectedVertexIndex = draftRing.indices.last
        }
        isAddingPoint = false
    }

    private func deleteSelectedVertex() {
        guard let selectedVertexIndex,
              draftRing.indices.contains(selectedVertexIndex),
              draftRing.count > 3 else {
            return
        }

        pushHistory()
        draftRing.remove(at: selectedVertexIndex)
        self.selectedVertexIndex = draftRing.indices.contains(selectedVertexIndex)
            ? selectedVertexIndex
            : draftRing.indices.last
    }

    private func undo() {
        guard let previousRing = history.popLast() else {
            return
        }

        draftRing = previousRing
        selectedVertexIndex = selectedVertexIndex.flatMap { previousRing.indices.contains($0) ? $0 : previousRing.indices.last }
    }

    private func resetDraft() {
        guard draftRing != initialRing else {
            return
        }

        pushHistory()
        draftRing = initialRing
        selectedVertexIndex = draftRing.indices.first
        isAddingPoint = false
    }

    private func pushHistory() {
        guard history.last != draftRing else {
            return
        }

        history.append(draftRing)
        if history.count > 40 {
            history.removeFirst()
        }
    }

    private func isValidCoordinate(_ coordinate: Coordinate) -> Bool {
        (-90...90).contains(coordinate.latitude)
            && (-180...180).contains(coordinate.longitude)
    }

    private func copyExportPayload() {
        UIPasteboard.general.string = exportPayload
        didCopyExport = true
    }

    private var exportPayload: String {
        let bounds = BoundaryEditorBounds(coordinates: draftRing, fallback: mountain.coordinate)
        let coordinates = draftRing.map { coordinate in
            #"{"latitude":\#(coordinate.latitude.boundaryJSONNumber),"longitude":\#(coordinate.longitude.boundaryJSONNumber)}"#
        }
        .joined(separator: ",")

        return """
        {
          "mountainId": "\(mountain.id.jsonEscaped)",
          "sourceTitle": "\(mountain.name.jsonEscaped) 디버그 에디터 확정 boundary 후보",
          "sourceURL": "debug-boundary-editor",
          "sourceQuality": "manualDebugBoundaryEditorCandidate",
          "createdYMD": "\(Self.createdYMD)",
          "bounds": {
            "minLatitude": \(bounds.minLatitude.boundaryJSONNumber),
            "maxLatitude": \(bounds.maxLatitude.boundaryJSONNumber),
            "minLongitude": \(bounds.minLongitude.boundaryJSONNumber),
            "maxLongitude": \(bounds.maxLongitude.boundaryJSONNumber)
          },
          "rings": [[\(coordinates)]]
        }
        """
    }

    private static var createdYMD: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: Date())
    }
}

private struct BoundaryEditorIconButton: View {
    let systemName: String
    let accessibilityLabel: String
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.headline.weight(.bold))
                .foregroundStyle(isDisabled ? SantagoTheme.mutedText.opacity(0.44) : SantagoTheme.deepGreen)
                .frame(width: 44, height: 44)
                .background(SantagoTheme.softWhite.opacity(isDisabled ? 0.68 : 0.94))
                .clipShape(Circle())
                .shadow(color: SantagoTheme.albumShadow.opacity(isDisabled ? 0.2 : 0.72), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct BoundaryEditorToolButton: View {
    let systemName: String
    let title: String
    var isActive = false
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemName)
                    .font(.headline.weight(.bold))
                Text(title)
                    .font(.caption2.weight(.heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .foregroundStyle(foregroundColor)
            .frame(width: 62, height: 54)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityLabel(title)
    }

    private var foregroundColor: Color {
        if isDisabled {
            return SantagoTheme.mutedText.opacity(0.46)
        }

        return isActive ? .white : SantagoTheme.deepGreen
    }

    private var backgroundColor: Color {
        if isDisabled {
            return SantagoTheme.mist.opacity(0.36)
        }

        return isActive ? SantagoTheme.deepGreen : SantagoTheme.mist.opacity(0.82)
    }
}

private struct MountainBoundaryExportSheet: View {
    let payload: String
    let didCopyExport: Bool
    let onCopy: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(payload)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(SantagoTheme.ink)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(SantagoTheme.mist.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(20)
            }
            .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle(didCopyExport ? "복사됨" : "Boundary JSON")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("닫기") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("복사") {
                        onCopy()
                    }
                }
            }
        }
    }
}

private struct BoundaryEditorBounds {
    let minLatitude: Double
    let maxLatitude: Double
    let minLongitude: Double
    let maxLongitude: Double

    init(coordinates: [Coordinate], fallback: Coordinate) {
        let sourceCoordinates = coordinates.isEmpty ? [fallback] : coordinates
        minLatitude = sourceCoordinates.map(\.latitude).min() ?? fallback.latitude
        maxLatitude = sourceCoordinates.map(\.latitude).max() ?? fallback.latitude
        minLongitude = sourceCoordinates.map(\.longitude).min() ?? fallback.longitude
        maxLongitude = sourceCoordinates.map(\.longitude).max() ?? fallback.longitude
    }
}

private extension Double {
    var boundaryJSONNumber: String {
        String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), self)
    }
}

private extension String {
    var jsonEscaped: String {
        replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}

private extension Mountain {
    var isBlackYak100PlusBoundaryDebugTarget: Bool {
        guard !isBlackYak100 else {
            return false
        }

        return sourceReference?.contains("명산100+") == true
    }

    var boundaryDebugDisplayName: String {
        if let regionName, !regionName.isEmpty {
            return "\(name) · \(regionName)"
        }

        return name
    }

    var boundaryDebugSubtitle: String {
        let elevationText = elevationMeters.map { "\($0.formatted())m" } ?? "고도 미확인"
        return "\(id) · \(elevationText)"
    }
}

private extension AlbumMapBoundarySourceKind {
    var boundaryDebugTitle: String {
        switch self {
        case .mountainBoundary:
            "산별"
        case .nationalParkBoundary:
            "국립공원"
        case .radiusFallback:
            "반경"
        }
    }

    var boundaryDebugTint: Color {
        switch self {
        case .mountainBoundary:
            SantagoTheme.deepGreen
        case .nationalParkBoundary:
            SantagoTheme.sage
        case .radiusFallback:
            SantagoTheme.peach
        }
    }
}
#endif
