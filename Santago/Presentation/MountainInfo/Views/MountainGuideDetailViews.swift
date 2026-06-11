import SwiftUI

struct MountainGuideDetailView: View {
    let guide: MountainGuide
    @State private var viewModel: MountainGuideDetailViewModel

    init(guide: MountainGuide) {
        self.guide = guide
        _viewModel = State(initialValue: MountainGuideDetailViewModel(guide: guide))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                MountainGuideCover(guide: guide)
                MountainGuidePanel(guide: guide)
                MountainCourseSection(guide: guide, selectedCourseID: $viewModel.selectedCourseID)
                MountainGuideSourceCard(guide: guide)
            }
            .padding(20)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle(guide.mountain.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MountainGuideCover: View {
    let guide: MountainGuide
    private let height: CGFloat = 240

    var body: some View {
        GeometryReader { proxy in
            coverContent(width: proxy.size.width)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .stroke(.white.opacity(0.7), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow, radius: 22, y: 12)
    }

    private func coverContent(width: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            PhotoPlaceholderView()
                .frame(width: width, height: height)
                .clipped()

            LinearGradient(
                colors: [.clear, .black.opacity(0.12), .black.opacity(0.52)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 9) {
                Text(guide.profile.regionName)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.84))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(.black.opacity(0.22))
                    .clipShape(Capsule())

                Text(guide.mountain.name)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Text("\(guide.profile.elevationMeters)m · \(guide.profile.primaryTrailName)")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .padding(20)

            MountainCharacterView(mountain: guide.mountain)
                .frame(width: 70, height: 70)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .frame(width: width, height: height)
    }
}

struct MountainCourseSection: View {
    let guide: MountainGuide
    @Binding var selectedCourseID: String?
    @State private var fullScreenCourse: MountainCourse?
    private let boundaryOverlay: AlbumMapBoundaryOverlay

    init(guide: MountainGuide, selectedCourseID: Binding<String?>) {
        self.guide = guide
        _selectedCourseID = selectedCourseID
        boundaryOverlay = AlbumMapBoundaryOverlay.resolve(for: guide.mountain)
    }

    private var selectedCourse: MountainCourse? {
        guide.courses.first { $0.id == selectedCourseID } ?? guide.courses.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ExpansionSectionHeader(
                eyebrow: "코스",
                title: "\(guide.mountain.name) 지도",
                subtitle: "좌표가 확인된 대표 코스만 먼저 보여줘요"
            )

            if let selectedCourse {
                MountainCourseMapCard(course: selectedCourse) {
                    fullScreenCourse = selectedCourse
                }
                MountainCourseList(courses: guide.courses, selectedCourseID: $selectedCourseID)
            } else {
                EmptyCourseCard()
            }
        }
        .fullScreenCover(item: $fullScreenCourse) { course in
            MountainCourseFullScreenMapView(course: course, boundaryOverlay: boundaryOverlay)
        }
    }
}

struct MountainCourseMapCard: View {
    let course: MountainCourse
    let onExpand: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            NaverMountainCourseMapView(course: course)
            .frame(height: 230)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(alignment: .topLeading) {
                StageBadge(text: course.sourceQuality.displayTitle)
                    .padding(14)
            }
            .overlay(alignment: .topTrailing) {
                Button(action: onExpand) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.callout.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .frame(width: 38, height: 38)
                        .background(SantagoTheme.softWhite.opacity(0.92))
                        .clipShape(Circle())
                        .shadow(color: SantagoTheme.albumShadow, radius: 8, y: 4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("코스 지도 크게 보기")
                .padding(14)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(.white.opacity(0.72), lineWidth: 1)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(course.name)
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.ink)

                Text(course.summary)
                    .font(.footnote)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    CourseMetric(icon: "chart.line.uptrend.xyaxis", title: "난이도", value: course.difficulty.displayTitle)
                    CourseMetric(icon: "figure.walk", title: "거리", value: course.distanceDisplayText)
                    CourseMetric(icon: "clock.fill", title: "시간", value: course.durationDisplayText)
                }

                if course.hasElevationProfile {
                    CourseElevationProfileCard(course: course)
                }

                CourseSourceLinksView(sources: course.sources)
            }
        }
        .padding(16)
        .santagoCard(cornerRadius: 30, shadowOpacity: 0.72)
    }
}

struct MountainCourseFullScreenMapView: View {
    let course: MountainCourse
    let boundaryOverlay: AlbumMapBoundaryOverlay?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .bottom) {
            NaverMountainCourseMapView(
                course: course,
                boundaryOverlay: boundaryOverlay,
                contentInset: UIEdgeInsets(top: 110, left: 24, bottom: 260, right: 24),
                cameraPadding: UIEdgeInsets(top: 118, left: 32, bottom: 300, right: 32)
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
                MountainCourseFullScreenHeader(course: course) {
                    dismiss()
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                Spacer(minLength: 0)

                MountainCourseFullScreenPanel(course: course)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 18)
            }
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
    }
}

struct MountainCourseFullScreenHeader: View {
    let course: MountainCourse
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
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

            VStack(alignment: .leading, spacing: 3) {
                Text("코스 지도")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.sage)
                Text(course.name)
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

            Spacer(minLength: 0)
        }
    }
}

struct MountainCourseFullScreenPanel: View {
    let course: MountainCourse

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("현재 선택된 코스")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(SantagoTheme.sage)
                    Text(course.name)
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(SantagoTheme.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                }

                Spacer(minLength: 12)

                Text(course.sourceQuality.displayTitle)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(SantagoTheme.mist.opacity(0.9))
                    .clipShape(Capsule())
            }

            Text("\(course.startPoint.name) → \(course.endPoint?.name ?? "목적지")")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            HStack(spacing: 10) {
                CourseMetric(icon: "chart.line.uptrend.xyaxis", title: "난이도", value: course.difficulty.displayTitle)
                CourseMetric(icon: "figure.walk", title: "거리", value: course.distanceDisplayText)
                CourseMetric(icon: "clock.fill", title: "시간", value: course.durationDisplayText)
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
}


struct MountainCourseList: View {
    let courses: [MountainCourse]
    @Binding var selectedCourseID: String?

    var body: some View {
        VStack(spacing: 12) {
            ForEach(courses) { course in
                Button {
                    selectedCourseID = course.id
                } label: {
                    MountainCourseRow(
                        course: course,
                        isSelected: selectedCourseID == course.id
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct MountainCourseRow: View {
    let course: MountainCourse
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(course.name)
                        .font(.headline)
                        .foregroundStyle(SantagoTheme.ink)
                    Text("\(course.startPoint.name) → \(course.endPoint?.name ?? "목적지")")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SantagoTheme.mutedText)
                        .lineLimit(1)
                }

                Spacer()

                Text(course.difficulty.displayTitle)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(course.difficulty.tint)
            }

            HStack(spacing: 8) {
                InlineStatus(icon: "figure.walk", title: course.distanceDisplayText, tint: SantagoTheme.sage)
                InlineStatus(icon: "clock.fill", title: course.durationDisplayText, tint: SantagoTheme.sky)
                InlineStatus(icon: "map", title: course.sourceQuality.displayTitle, tint: SantagoTheme.meadow)
            }
        }
        .padding(16)
        .background(isSelected ? SantagoTheme.mist.opacity(0.86) : SantagoTheme.softWhite.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(isSelected ? SantagoTheme.sage.opacity(0.62) : .white.opacity(0.68), lineWidth: 1.5)
        }
    }
}

struct CourseMetric: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
            Text(value)
                .font(.caption.weight(.heavy))
                .foregroundStyle(SantagoTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(.white.opacity(0.58))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct CourseElevationProfileCard: View {
    let course: MountainCourse

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("획득 고도")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(SantagoTheme.sage)
                    Text(course.elevationGainDisplayText)
                        .font(.title3.weight(.heavy))
                        .foregroundStyle(SantagoTheme.ink)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("최고 고도")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(SantagoTheme.mutedText)
                    Text(course.maxElevationDisplayText)
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }
            }

            if let profile = course.elevationProfile, profile.count >= 2 {
                CourseElevationGraph(profile: profile)
                    .frame(height: 86)
            }

            if let elevationSource = course.elevationSource {
                Link(destination: elevationSource.url) {
                    Label(elevationSource.title, systemImage: "chart.xyaxis.line")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(SantagoTheme.mist.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct CourseElevationGraph: View {
    let profile: [CourseElevationPoint]

    var body: some View {
        Canvas { context, size in
            let points = chartPoints(in: size)
            guard points.count >= 2 else {
                return
            }

            let gridColor = SantagoTheme.deepGreen.opacity(0.10)
            for ratio in [0.25, 0.5, 0.75] {
                var gridLine = Path()
                let y = size.height * ratio
                gridLine.move(to: CGPoint(x: 0, y: y))
                gridLine.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(gridLine, with: .color(gridColor), lineWidth: 1)
            }

            var fillPath = Path()
            fillPath.move(to: CGPoint(x: points[0].x, y: size.height))
            points.forEach { fillPath.addLine(to: $0) }
            fillPath.addLine(to: CGPoint(x: points[points.count - 1].x, y: size.height))
            fillPath.closeSubpath()
            context.fill(fillPath, with: .color(SantagoTheme.sage.opacity(0.16)))

            var linePath = Path()
            linePath.move(to: points[0])
            points.dropFirst().forEach { linePath.addLine(to: $0) }
            context.stroke(linePath, with: .color(SantagoTheme.deepGreen), lineWidth: 3)
        }
    }

    private func chartPoints(in size: CGSize) -> [CGPoint] {
        let minElevation = Double(profile.map(\.elevationMeters).min() ?? 0)
        let maxElevation = Double(profile.map(\.elevationMeters).max() ?? 1)
        let elevationRange = max(maxElevation - minElevation, 1)
        let maxDistance = max(profile.last?.distanceKm ?? 1, 0.001)

        return profile.map { point in
            let x = size.width * point.distanceKm / maxDistance
            let normalizedElevation = (Double(point.elevationMeters) - minElevation) / elevationRange
            let y = size.height - (size.height * normalizedElevation)
            return CGPoint(x: x, y: y)
        }
    }
}

struct CourseSourceLinksView: View {
    let sources: [MountainCourseSource]

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "link")
                .font(.caption2.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)

            ForEach(sources.prefix(2)) { source in
                Link(destination: source.url) {
                    Text(source.title)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct MountainGuideSourceCard: View {
    let guide: MountainGuide

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("정보 기준", systemImage: "info.circle.fill")
                .font(.headline)
                .foregroundStyle(SantagoTheme.deepGreen)

            VStack(spacing: 8) {
                SourceReferenceInfoRow(
                    icon: "mountain.2.fill",
                    title: "기본 정보",
                    sources: guide.profile.sourceReferences,
                    tint: SantagoTheme.sage
                )
                InfoRow(icon: "map.fill", title: "코스", value: guide.courseSourceSummaryText, tint: SantagoTheme.meadow)
                InfoRow(icon: "cloud.sun.fill", title: "날씨", value: guide.weather.sourceDescription, tint: SantagoTheme.sky)
                InfoRow(icon: "checkmark.seal.fill", title: "입산 안내", value: guide.accessControl.sourceDescription, tint: SantagoTheme.sage)
                InfoRow(icon: "bus.fill", title: "교통/주차", value: guide.transitParking.sourceDescription, tint: SantagoTheme.meadow)
            }
        }
        .padding(18)
        .santagoCard(cornerRadius: 26, shadowOpacity: 0.68)
    }
}


struct MountainGuidePanel: View {
    let guide: MountainGuide
    var context: MountainGuidePanelContext = .guide

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ExpansionSectionHeader(
                eyebrow: context.eyebrow,
                title: context.title(for: guide.mountain),
                subtitle: context.subtitle
            )

            VStack(alignment: .leading, spacing: 12) {
                Text(guide.profile.summary)
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineSpacing(4)

                HStack(spacing: 10) {
                    GuideMetric(icon: "mountain.2.fill", title: "고도", value: guide.elevationDisplayText)
                    GuideMetric(icon: "sparkles", title: "산행 포인트", value: guide.featurePointDisplayText)
                }

                if context == .guide {
                    WeatherAccessRow(guide: guide)
                    TransitParkingRow(info: guide.transitParking)
                } else {
                    MountainStorySourceRow(sources: guide.profile.sourceReferences)
                }
            }
        }
        .padding(18)
        .santagoCard(cornerRadius: 28, shadowOpacity: 0.75)
    }
}


struct MountainStorySourceRow: View {
    let sources: [MountainSourceReference]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("출처", systemImage: "doc.text.magnifyingglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(SantagoTheme.sage)

            MountainSourceLinksView(sources: sources)
        }
        .padding(.top, 2)
    }
}

struct SourceReferenceInfoRow: View {
    let icon: String
    let title: String
    let sources: [MountainSourceReference]
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.footnote.weight(.bold))
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
                .background(tint.opacity(0.13))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SantagoTheme.mutedText)

                MountainSourceLinksView(sources: sources)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(SantagoTheme.softWhite.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct MountainSourceLinksView: View {
    let sources: [MountainSourceReference]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(sources) { source in
                Link(destination: source.url) {
                    HStack(spacing: 6) {
                        Text(source.title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        Image(systemName: "arrow.up.right.square")
                            .font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(SantagoTheme.deepGreen)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct WeatherAccessRow: View {
    let guide: MountainGuide

    var body: some View {
        VStack(spacing: 10) {
            InfoRow(
                icon: guide.weather.condition.symbolName,
                title: "날씨",
                value: guide.weather.detailDisplayText,
                tint: SantagoTheme.sky
            )
            InfoRow(
                icon: guide.accessControl.status.symbolName,
                title: "입산 안내",
                value: "\(guide.accessControl.title) · \(guide.accessControl.message)",
                tint: SantagoTheme.sage
            )
        }
    }
}

struct TransitParkingRow: View {
    let info: TransitParkingInfo

    var body: some View {
        VStack(spacing: 10) {
            InfoRow(
                icon: "bus.fill",
                title: "대중교통",
                value: info.publicTransitSummary,
                tint: SantagoTheme.meadow
            )
            InfoRow(
                icon: "parkingsign.circle.fill",
                title: "주차",
                value: info.parkingSummary,
                tint: SantagoTheme.peach
            )
        }
    }
}
