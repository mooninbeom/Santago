import SwiftUI

struct SectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(SantagoTheme.ink)
            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(SantagoTheme.mutedText)
        }
    }
}

struct SummaryPill: View {
    let summary: AnalysisSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("최근 업데이트")
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
            Text("전체 \(summary.totalPhotoCount)장 중 산 근처 사진 \(summary.matchedPhotoCount)장")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(SantagoTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.white.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct AlbumStatusBanner: View {
    let icon: String
    let text: String
    var tint: Color = SantagoTheme.sage
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .padding(.top, 1)
                Text(text)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let actionTitle, let action {
                Button(action: action) {
                    Label(actionTitle, systemImage: "gearshape")
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .font(.caption.weight(.bold))
                .foregroundStyle(tint)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(tint.opacity(0.12))
                .clipShape(Capsule())
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(SantagoTheme.deepGreen)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SantagoTheme.softWhite.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct AlbumChip: View {
    enum Style {
        case light
        case dark
    }

    let icon: String
    let text: String
    var style: Style = .light

    var body: some View {
        Label(text, systemImage: icon)
            .font(.caption.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(style == .dark ? .white : SantagoTheme.deepGreen)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(style == .dark ? .black.opacity(0.28) : .white.opacity(0.78))
            .clipShape(Capsule())
    }
}

struct BrandMarkView: View {
    let size: CGFloat

    var body: some View {
        Image("LaunchAppIcon")
            .resizable()
            .scaledToFit()
            .padding(size * 0.08)
        .frame(width: size, height: size)
        .background(SantagoTheme.softWhite.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
        .shadow(color: SantagoTheme.albumShadow, radius: 16, y: 8)
    }
}

struct PreparedMountainSection: View {
    let title: String
    let subtitle: String
    private let mountains = Array(
        MountainStore.load()
            .filter(\.isBlackYak100)
            .sorted { ($0.blackYak100Order ?? Int.max) < ($1.blackYak100Order ?? Int.max) }
            .prefix(12)
    )

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: title, subtitle: subtitle)

            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(mountains) { mountain in
                        PreparedMountainCard(mountain: mountain)
                            .frame(width: 188)
                    }
                }
                .padding(.horizontal, 1)
                .padding(.bottom, 4)
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct PreparedMountainCard: View {
    let mountain: Mountain

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                MountainCharacterView(mountain: mountain)
                    .frame(width: 52, height: 52)
                Spacer()
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(SantagoTheme.sage)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(mountain.albumDisplayName)
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.ink)

                Text(collectionDescription)
                    .font(.caption)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(height: 154, alignment: .top)
        .santagoCard(cornerRadius: 24, shadowOpacity: 0.7)
    }

    private var collectionDescription: String {
        if mountain.isNationalPark {
            return "국립공원 컬렉션"
        }
        return "자동 앨범 대상"
    }
}

struct MountainAlbumCollection: Identifiable {
    let mountain: Mountain
    let records: [HikeRecord]

    var id: String { mountain.albumGroupingID }

    var latestDate: Date {
        records.map(\.startDate).max() ?? .distantPast
    }

    var photoCount: Int {
        records.reduce(0) { $0 + $1.photoCount }
    }

    var coverRecord: HikeRecord? {
        records.sorted { $0.startDate > $1.startDate }.first
    }
}

struct MountainCollectionCard: View {
    let model: HikeLibraryModel
    let collection: MountainAlbumCollection

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PhotoThumbnailView(
                model: model,
                localIdentifier: collection.coverRecord?.coverPhotoID ?? "",
                targetSize: CGSize(width: 360, height: 240)
            )
            .frame(height: 92)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(.white.opacity(0.7), lineWidth: 1)
            }
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(collection.mountain.albumDisplayName)
                        .font(.title3.bold())
                        .foregroundStyle(SantagoTheme.ink)
                        .lineLimit(1)

                    Spacer()

                    Text("\(collection.records.count)")
                        .font(.headline.bold())
                        .foregroundStyle(SantagoTheme.deepGreen)
                }

                Text("\(collection.photoCount)장의 사진이 모였어요")
                    .font(.caption)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineLimit(2)
            }
        }
        .padding(16)
        .frame(height: 208, alignment: .top)
        .santagoCard(cornerRadius: 26, shadowOpacity: 0.75)
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityLabel("\(collection.mountain.albumDisplayName), 앨범 \(collection.records.count)개, 사진 \(collection.photoCount)장")
    }
}

extension AnalysisSummary {
    var albumCountText: String {
        "\(lastUpdatedText) · 앨범 \(generatedRecordCount)개"
    }

    var lastUpdatedText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "M월 d일 HH:mm"
        return formatter.string(from: analyzedAt)
    }
}

extension PhotoAccessStatus {
    var displayText: String {
        switch self {
        case .notDetermined:
            return "사진 접근 대기"
        case .authorized:
            return "사진 전체 접근"
        case .limited:
            return "선택한 사진 접근"
        case .denied:
            return "사진 접근 꺼짐"
        case .restricted:
            return "사진 접근 제한"
        }
    }
}

extension HikeRecord {
    var dateRangeText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy.MM.dd"

        if Calendar.current.isDate(startDate, inSameDayAs: endDate) {
            return formatter.string(from: startDate)
        }

        let shortFormatter = DateFormatter()
        shortFormatter.locale = Locale(identifier: "ko_KR")
        shortFormatter.dateFormat = "MM.dd"

        return "\(formatter.string(from: startDate)) - \(shortFormatter.string(from: endDate))"
    }

    var tripLengthText: String {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)
        let days = calendar.dateComponents([.day], from: start, to: end).day ?? 0

        if days <= 0 {
            return "당일 산행"
        }

        return "\(days + 1)일 산행"
    }
}

#Preview("Shared Album Components") {
    SantagoPreviewFixtures.scrollCanvas {
        SectionHeader(title: "최근 산행", subtitle: "가장 최근에 앨범에 담긴 기록")
        SummaryPill(summary: SantagoPreviewFixtures.summary)
        AlbumStatusBanner(
            icon: "checkmark.circle.fill",
            text: "최근 업데이트 5월 17일 21:00 · 앨범 3개",
            tint: SantagoTheme.sage
        )

        HStack(spacing: 8) {
            AlbumChip(icon: "calendar", text: "2026.05.17")
            AlbumChip(icon: "photo.on.rectangle", text: "28장", style: .dark)
        }
        .padding()
        .background(.black.opacity(0.25))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

        BrandMarkView(size: 96)
        PreparedMountainSection(title: "산별 컬렉션", subtitle: "사진이 발견되면 자동으로 쌓여요")
        PreparedMountainCard(mountain: SantagoPreviewFixtures.mountain)
            .frame(width: 188)
        MountainCollectionCard(
            model: SantagoPreviewFixtures.model(),
            collection: SantagoPreviewFixtures.mountainAlbumCollection
        )
        .frame(width: 214)
    }
}
