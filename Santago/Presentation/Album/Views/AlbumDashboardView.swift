import MapKit
import SwiftUI
import UIKit

enum AlbumRoute: Hashable {
    case record(UUID)
    case mountainCollection(String)
    case allMountainCollections
    case mountainMap
    case allRecords
    case candidateReview
}

struct HikeRecordsView: View {
    let model: HikeLibraryModel
    @State private var viewModel: AlbumDashboardViewModel
    @State private var path: [AlbumRoute] = []

    init(model: HikeLibraryModel) {
        self.model = model
        _viewModel = State(initialValue: AlbumDashboardViewModel(appViewModel: model))
    }

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        AlbumHeroView(viewModel: viewModel)
                        if !model.pendingHikeCandidates.isEmpty {
                            HikeCandidateInboxBanner(
                                pendingCount: model.pendingHikeCandidates.count,
                                archivedCount: model.autoArchivedCandidateCount
                            ) {
                                path.append(.candidateReview)
                            }
                        }

                        if viewModel.records.isEmpty {
                            EmptyAlbumStarterPanel(model: model)
                            PreparedMountainSection(title: "산별 컬렉션", subtitle: "사진이 발견되면 이 컬렉션에 자동으로 쌓여요")
                        } else {
                            RecentHikeSection(model: model, records: viewModel.recordsForArchive)
                            if let recentRecord = viewModel.recordsForArchive.first {
                                AlbumMapEntrySection(
                                    record: recentRecord,
                                    mountainCount: viewModel.mountainCount,
                                    photoCount: viewModel.totalPhotos
                                )
                            }
                            MountainCollectionSection(model: model, collections: viewModel.mountainCollections)
                            AlbumArchiveSection(model: model, records: viewModel.recentRecordsForArchive)
                        }
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 54)
                    .frame(width: max(0, proxy.size.width - 40), alignment: .leading)
                    .padding(.horizontal, 20)
                }
                .scrollIndicators(.hidden)
            }
            .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("산타고")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: AlbumRoute.self) { route in
                destination(for: route)
            }
        }
    }

    @ViewBuilder
    private func destination(for route: AlbumRoute) -> some View {
        switch route {
        case .record(let id):
            if let record = viewModel.record(for: id) {
                HikeRecordDetailView(model: model, record: record)
            } else {
                MissingAlbumView()
            }
        case .mountainCollection(let groupingID):
            if let collection = viewModel.mountainCollection(for: groupingID) {
                MountainAlbumDetailView(model: model, collection: collection)
            } else {
                MissingAlbumView()
            }
        case .allMountainCollections:
            AllMountainCollectionsView(model: model, collections: viewModel.mountainCollections)
        case .mountainMap:
            AlbumMountainMapView(model: model, collections: viewModel.mountainCollections)
        case .allRecords:
            AllHikeRecordsView(model: model, records: viewModel.recordsForArchive)
        case .candidateReview:
            HikeCandidateInboxView(model: model)
        }
    }
}

private struct HikeCandidateInboxBanner: View {
    let pendingCount: Int
    let archivedCount: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(SantagoTheme.mist.opacity(0.92))
                        .frame(width: 44, height: 44)

                    Image(systemName: "checklist.checked")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("확인할 산행 후보 \(pendingCount)개")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(SantagoTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)

                    Text("확인하지 않을 후보는 내 정보의 보관한 앨범에 남겨둘 수 있어요.")
                        .font(.caption)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if archivedCount > 0 {
                        Label("보관 \(archivedCount)개", systemImage: "archivebox.fill")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(SantagoTheme.deepGreen)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(SantagoTheme.meadow.opacity(0.42))
                            .clipShape(Capsule())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 34, height: 34)
                    .background(SantagoTheme.mist.opacity(0.88))
                    .clipShape(Circle())
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .santagoCard(cornerRadius: 24, shadowOpacity: 0.62)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("확인할 산행 후보 \(pendingCount)개")
    }
}

struct AlbumHeroView: View {
    @Environment(\.openURL) private var openURL
    let viewModel: AlbumDashboardViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 16) {
                Text("내 산행 앨범")
                    .font(.system(.title, design: .rounded, weight: .heavy))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Spacer()

                Button(action: viewModel.updateAlbum) {
                    ZStack {
                        Circle()
                            .fill(SantagoTheme.softWhite)
                            .frame(width: 44, height: 44)
                            .shadow(color: SantagoTheme.albumShadow, radius: 12, y: 6)

                        if viewModel.isUpdatingAlbum {
                            ProgressView()
                                .controlSize(.small)
                                .tint(SantagoTheme.deepGreen)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(SantagoTheme.deepGreen)
                        }
                    }
                }
                .disabled(viewModel.isUpdatingAlbum)
                .accessibilityLabel("앨범 업데이트")
                .accessibilityValue(viewModel.isUpdatingAlbum ? "사진첩을 확인하는 중" : "")
            }

            HStack(spacing: 10) {
                HeroStat(icon: "figure.hiking", value: "\(viewModel.records.count)", title: "산행")
                HeroStat(icon: "photo.stack", value: "\(viewModel.totalPhotos)", title: "사진")
                HeroStat(icon: "mountain.2.fill", value: "\(viewModel.mountainCount)", title: "산")
            }

            AlbumStatusBanner(
                icon: viewModel.status.icon,
                text: viewModel.status.text,
                tint: viewModel.status.tint,
                actionTitle: viewModel.status.actionTitle,
                action: statusAction(for: viewModel.status.actionKind)
            )
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .santagoCard(cornerRadius: 34)
    }

    private func statusAction(for actionKind: AlbumDashboardStatusAction?) -> (() -> Void)? {
        guard let actionKind else {
            return nil
        }

        return {
            switch actionKind {
            case .openSettings:
                openAppSettings()
            }
        }
    }

    private func openAppSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else {
            return
        }

        openURL(settingsURL)
    }
}

private struct HeroStat: View {
    let icon: String
    let value: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(SantagoTheme.ink)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.white.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct AlbumMapEntrySection: View {
    let record: HikeRecord
    let mountainCount: Int
    let photoCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "산행 지도", subtitle: "다녀온 산을 지도에서 한눈에 봐요")

            NavigationLink(value: AlbumRoute.mountainMap) {
                AlbumMapEntryCard(
                    coordinate: record.mountain.coordinate,
                    mountainCount: mountainCount,
                    photoCount: photoCount
                )
            }
            .buttonStyle(.plain)
        }
    }
}

private struct AlbumMapEntryCard: View {
    let coordinate: Coordinate
    let mountainCount: Int
    let photoCount: Int

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AlbumMapSnapshotView(coordinate: coordinate)

            LinearGradient(
                colors: [
                    .black.opacity(0.04),
                    .black.opacity(0.10),
                    SantagoTheme.deepGreen.opacity(0.78)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            AlbumMapCenterPin()
                .offset(y: -14)

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Spacer()

                    Image(systemName: "arrow.up.right")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .frame(width: 46, height: 46)
                        .background(.white.opacity(0.86))
                        .clipShape(Circle())
                        .shadow(color: .black.opacity(0.12), radius: 10, y: 5)
                        .accessibilityHidden(true)
                }

                Spacer()

                Text("\(mountainCount)개 산 · \(photoCount)장 사진")
                    .font(.system(.title3, design: .rounded, weight: .heavy))
                    .foregroundStyle(.white)
            }
            .padding(18)
        }
        .frame(height: 178)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(.white.opacity(0.7), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow, radius: 22, y: 12)
        .accessibilityLabel("산행 지도, \(mountainCount)개 산, \(photoCount)장 사진")
    }
}

private struct AlbumMapSnapshotView: View {
    let coordinate: Coordinate
    @State private var snapshotImage: UIImage?
    @State private var snapshotIdentifier: String?

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let requestID = snapshotRequestID(for: size)

            ZStack {
                AlbumMapSnapshotFallback()

                if let snapshotImage {
                    Image(uiImage: snapshotImage)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
            .task(id: requestID) {
                await loadSnapshot(size: size, requestID: requestID)
            }
        }
    }

    private func snapshotRequestID(for size: CGSize) -> String {
        let width = max(1, Int(size.width.rounded()))
        let height = max(1, Int(size.height.rounded()))
        return "\(coordinate.latitude):\(coordinate.longitude):\(width)x\(height)"
    }

    @MainActor
    private func loadSnapshot(size: CGSize, requestID: String) async {
        guard size.width > 1, size.height > 1 else {
            return
        }

        guard snapshotIdentifier != requestID else {
            return
        }

        snapshotIdentifier = requestID
        snapshotImage = nil

        let image = await makeSnapshot(size: size)
        guard !Task.isCancelled else {
            return
        }

        withAnimation(.easeOut(duration: 0.24)) {
            snapshotImage = image
        }
    }

    private func makeSnapshot(size: CGSize) async -> UIImage? {
        await withCheckedContinuation { continuation in
            let options = MKMapSnapshotter.Options()
            options.region = MKCoordinateRegion(
                center: coordinate.locationCoordinate,
                latitudinalMeters: 32_000,
                longitudinalMeters: 32_000
            )
            options.size = CGSize(
                width: max(1, size.width),
                height: max(1, size.height)
            )
            options.scale = UIScreen.main.scale
            options.mapType = .standard

            let snapshotter = MKMapSnapshotter(options: options)
            snapshotter.start { snapshot, _ in
                continuation.resume(returning: snapshot?.image)
            }
        }
    }
}

private struct AlbumMapCenterPin: View {
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle()
                    .fill(SantagoTheme.deepGreen)
                    .frame(width: 52, height: 52)
                    .shadow(color: .black.opacity(0.22), radius: 12, y: 7)

                Image(systemName: "mountain.2.fill")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(.white)
            }

            Triangle()
                .fill(SantagoTheme.deepGreen)
                .frame(width: 18, height: 13)
                .offset(y: -3)
        }
        .overlay(alignment: .bottom) {
            Circle()
                .fill(.white.opacity(0.9))
                .frame(width: 12, height: 12)
                .offset(y: -3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }
}

private struct AlbumMapSnapshotFallback: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    SantagoTheme.mist,
                    SantagoTheme.meadow.opacity(0.76),
                    SantagoTheme.sage.opacity(0.82)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            ForEach(0..<6) { index in
                RoundedRectangle(cornerRadius: 40, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
                    .frame(width: CGFloat(180 + index * 52), height: CGFloat(78 + index * 32))
                    .rotationEffect(.degrees(Double(index * 9 - 16)))
                    .offset(x: CGFloat(index * 18 - 56), y: CGFloat(index * 10 - 26))
            }

            Path { path in
                path.move(to: CGPoint(x: 20, y: 132))
                path.addCurve(
                    to: CGPoint(x: 360, y: 70),
                    control1: CGPoint(x: 104, y: 78),
                    control2: CGPoint(x: 218, y: 156)
                )
            }
            .stroke(.white.opacity(0.32), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

private struct RecentHikeSection: View {
    let model: HikeLibraryModel
    let records: [HikeRecord]

    var body: some View {
        if let record = records.first {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "최근 산행", subtitle: "가장 최근에 앨범에 담긴 기록")

                NavigationLink(value: AlbumRoute.record(record.id)) {
                    HikeRecordCard(model: model, record: record, emphasis: .large)
                        .frame(minWidth: 0, maxWidth: .infinity)
                }
                .frame(minWidth: 0, maxWidth: .infinity)
                .buttonStyle(.plain)
            }
        }
    }
}

private struct MountainCollectionSection: View {
    let model: HikeLibraryModel
    let collections: [MountainAlbumCollection]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                SectionHeader(title: "산별 컬렉션", subtitle: "같은 산의 앨범을 한눈에 모아 봐요")

                Spacer(minLength: 8)

                NavigationLink(value: AlbumRoute.allMountainCollections) {
                    Text("전체 보기")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("전체 산별 컬렉션 보기")
            }

            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(collections) { collection in
                        NavigationLink(value: AlbumRoute.mountainCollection(collection.id)) {
                            MountainCollectionCard(model: model, collection: collection)
                                .frame(width: 214)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 4)
            }
            .padding(.horizontal, -20)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .scrollIndicators(.hidden)
        }
    }
}

private struct AlbumArchiveSection: View {
    let model: HikeLibraryModel
    let records: [HikeRecord]
    private let cardWidth: CGFloat = 292

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                SectionHeader(title: "앨범 보관함", subtitle: "쌓인 산행 앨범을 한곳에서 관리해요")

                Spacer(minLength: 8)

                NavigationLink(value: AlbumRoute.allRecords) {
                    Text("전체 보기")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("전체 산행 앨범 보기")
            }

            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(records) { record in
                        NavigationLink(value: AlbumRoute.record(record.id)) {
                            HikeRecordCard(model: model, record: record, emphasis: .regular)
                                .frame(width: cardWidth)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 4)
            }
            .padding(.horizontal, -20)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .scrollIndicators(.hidden)
        }
    }
}

private struct AllMountainCollectionsView: View {
    let model: HikeLibraryModel
    let collections: [MountainAlbumCollection]
    @State private var sortOption: MountainCollectionSortOption = .latest

    private var sortedCollections: [MountainAlbumCollection] {
        sortOption.sort(collections)
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        SectionHeader(title: "전체 산별 컬렉션", subtitle: "\(collections.count)개의 산을 \(sortOption.description) 모았어요")

                        Spacer(minLength: 8)

                        MountainCollectionSortMenu(selection: $sortOption)
                    }

                    ForEach(sortedCollections) { collection in
                        NavigationLink(value: AlbumRoute.mountainCollection(collection.id)) {
                            MountainCollectionListCard(model: model, collection: collection)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 20)
                .padding(.bottom, 54)
                .frame(width: max(0, proxy.size.width - 40), alignment: .leading)
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("전체 산별 컬렉션")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private enum MountainCollectionSortOption: String, CaseIterable, Identifiable {
    case latest
    case mountainName
    case mostVisits
    case mostPhotos

    var id: String { rawValue }

    var title: String {
        switch self {
        case .latest:
            return "최근 산행순"
        case .mountainName:
            return "이름 순"
        case .mostVisits:
            return "많이 다녀온 순"
        case .mostPhotos:
            return "사진 많은 순"
        }
    }

    var description: String {
        switch self {
        case .latest:
            return "최근 산행순으로"
        case .mountainName:
            return "이름 순으로"
        case .mostVisits:
            return "많이 다녀온 순으로"
        case .mostPhotos:
            return "사진 많은 순으로"
        }
    }

    func sort(_ collections: [MountainAlbumCollection]) -> [MountainAlbumCollection] {
        switch self {
        case .latest:
            return collections.sorted { lhs, rhs in
                if lhs.latestDate == rhs.latestDate {
                    return lhs.mountain.albumDisplayName.localizedStandardCompare(rhs.mountain.albumDisplayName) == .orderedAscending
                }
                return lhs.latestDate > rhs.latestDate
            }
        case .mountainName:
            return collections.sorted { lhs, rhs in
                let nameComparison = lhs.mountain.albumDisplayName.localizedStandardCompare(rhs.mountain.albumDisplayName)
                if nameComparison == .orderedSame {
                    return lhs.latestDate > rhs.latestDate
                }
                return nameComparison == .orderedAscending
            }
        case .mostVisits:
            return collections.sorted { lhs, rhs in
                if lhs.records.count == rhs.records.count {
                    return lhs.latestDate > rhs.latestDate
                }
                return lhs.records.count > rhs.records.count
            }
        case .mostPhotos:
            return collections.sorted { lhs, rhs in
                if lhs.photoCount == rhs.photoCount {
                    return lhs.latestDate > rhs.latestDate
                }
                return lhs.photoCount > rhs.photoCount
            }
        }
    }
}

private struct MountainCollectionSortMenu: View {
    @Binding var selection: MountainCollectionSortOption

    var body: some View {
        Menu {
            Picker("정렬", selection: $selection) {
                ForEach(MountainCollectionSortOption.allCases) { option in
                    Text(option.title)
                        .tag(option)
                }
            }
        } label: {
            Label(selection.title, systemImage: "arrow.up.arrow.down")
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .foregroundStyle(SantagoTheme.deepGreen)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(SantagoTheme.softWhite.opacity(0.82))
                .clipShape(Capsule())
        }
        .menuOrder(.fixed)
        .accessibilityLabel("산별 컬렉션 정렬")
        .accessibilityValue(selection.title)
    }
}

private struct MountainCollectionListCard: View {
    let model: HikeLibraryModel
    let collection: MountainAlbumCollection

    private var latestDateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter.string(from: collection.latestDate)
    }

    var body: some View {
        HStack(spacing: 14) {
            PhotoThumbnailView(
                model: model,
                localIdentifier: collection.coverRecord?.coverPhotoID ?? "",
                targetSize: CGSize(width: 260, height: 220)
            )
            .frame(width: 104, height: 92)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(.white.opacity(0.7), lineWidth: 1)
            }
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 9) {
                Text(collection.mountain.albumDisplayName)
                    .font(.title3.bold())
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Text("최근 산행 \(latestDateText)")
                    .font(.caption)
                    .foregroundStyle(SantagoTheme.mutedText)

                HStack(spacing: 8) {
                    AlbumChip(icon: "square.stack.3d.up.fill", text: "\(collection.records.count)개 앨범")
                    AlbumChip(icon: "photo.on.rectangle", text: "\(collection.photoCount)장")
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
        }
        .padding(14)
        .santagoCard(cornerRadius: 26, shadowOpacity: 0.72)
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityLabel("\(collection.mountain.albumDisplayName), 앨범 \(collection.records.count)개, 사진 \(collection.photoCount)장, 최근 산행 \(latestDateText)")
    }
}

private struct AllHikeRecordsView: View {
    let model: HikeLibraryModel
    let records: [HikeRecord]
    @State private var sortOption: HikeRecordSortOption = .latest

    private var sortedRecords: [HikeRecord] {
        sortOption.sort(records)
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        SectionHeader(title: "전체 산행 앨범", subtitle: "\(records.count)개의 산행 앨범을 \(sortOption.description) 모았어요")

                        Spacer(minLength: 8)

                        HikeRecordSortMenu(selection: $sortOption)
                    }

                    ForEach(sortedRecords) { record in
                        NavigationLink(value: AlbumRoute.record(record.id)) {
                            HikeRecordCard(model: model, record: record, emphasis: .regular)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 20)
                .padding(.bottom, 54)
                .frame(width: max(0, proxy.size.width - 40), alignment: .leading)
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("전체 산행 앨범")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private enum HikeRecordSortOption: String, CaseIterable, Identifiable {
    case latest
    case oldest
    case mostPhotos
    case mountainName

    var id: String { rawValue }

    var title: String {
        switch self {
        case .latest:
            return "최신순"
        case .oldest:
            return "오래된 순"
        case .mostPhotos:
            return "사진 많은 순"
        case .mountainName:
            return "산 이름순"
        }
    }

    var description: String {
        switch self {
        case .latest:
            return "최신순으로"
        case .oldest:
            return "오래된 순으로"
        case .mostPhotos:
            return "사진 많은 순으로"
        case .mountainName:
            return "산 이름순으로"
        }
    }

    func sort(_ records: [HikeRecord]) -> [HikeRecord] {
        switch self {
        case .latest:
            return records.sorted { lhs, rhs in
                lhs.startDate > rhs.startDate
            }
        case .oldest:
            return records.sorted { lhs, rhs in
                lhs.startDate < rhs.startDate
            }
        case .mostPhotos:
            return records.sorted { lhs, rhs in
                if lhs.photoCount == rhs.photoCount {
                    return lhs.startDate > rhs.startDate
                }
                return lhs.photoCount > rhs.photoCount
            }
        case .mountainName:
            return records.sorted { lhs, rhs in
                let nameComparison = lhs.mountain.albumDisplayName.localizedStandardCompare(rhs.mountain.albumDisplayName)
                if nameComparison == .orderedSame {
                    return lhs.startDate > rhs.startDate
                }
                return nameComparison == .orderedAscending
            }
        }
    }
}

private struct HikeRecordSortMenu: View {
    @Binding var selection: HikeRecordSortOption

    var body: some View {
        Menu {
            Picker("정렬", selection: $selection) {
                ForEach(HikeRecordSortOption.allCases) { option in
                    Text(option.title)
                        .tag(option)
                }
            }
        } label: {
            Label(selection.title, systemImage: "arrow.up.arrow.down")
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .foregroundStyle(SantagoTheme.deepGreen)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(SantagoTheme.softWhite.opacity(0.82))
                .clipShape(Capsule())
        }
        .menuOrder(.fixed)
        .accessibilityLabel("산행 앨범 정렬")
        .accessibilityValue(selection.title)
    }
}

#Preview("Album Dashboard") {
    HikeRecordsView(model: SantagoPreviewFixtures.model())
}

#Preview("Album Dashboard Empty") {
    HikeRecordsView(model: SantagoPreviewFixtures.emptyModel())
}

#Preview("Album Dashboard Updating") {
    HikeRecordsView(model: SantagoPreviewFixtures.updatingModel())
}

#Preview("Album Dashboard Components") {
    NavigationStack {
        SantagoPreviewFixtures.scrollCanvas {
            AlbumHeroView(viewModel: AlbumDashboardViewModel(appViewModel: SantagoPreviewFixtures.model()))

            HStack(spacing: 10) {
                HeroStat(icon: "figure.hiking", value: "12", title: "산행")
                HeroStat(icon: "photo.stack", value: "248", title: "사진")
                HeroStat(icon: "mountain.2.fill", value: "7", title: "산")
            }

            RecentHikeSection(
                model: SantagoPreviewFixtures.model(),
                records: SantagoPreviewFixtures.records
            )
            MountainCollectionSection(
                model: SantagoPreviewFixtures.model(),
                collections: AlbumDashboardViewModel(appViewModel: SantagoPreviewFixtures.model()).mountainCollections
            )
            AlbumArchiveSection(
                model: SantagoPreviewFixtures.model(),
                records: Array(SantagoPreviewFixtures.records.prefix(5))
            )
        }
        .navigationDestination(for: AlbumRoute.self) { _ in
            MissingAlbumView()
        }
    }
}
