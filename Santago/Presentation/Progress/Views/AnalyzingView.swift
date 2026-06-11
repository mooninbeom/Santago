import SwiftUI

struct AnalyzingView: View {
    let message: String
    var imageLoadProgress: AnalysisProgressCount?
    var canContinueInAlbum = false
    var onContinueInAlbum: (() -> Void)?
    private let stages = AnalysisProgressStage.defaultStages
    private let ultraCompactHeightThreshold: CGFloat = 700
    private let regularHeightThreshold: CGFloat = 830
    private var activeStageIndex: Int {
        AnalysisProgressStage.activeIndex(for: message)
    }

    var body: some View {
        GeometryReader { proxy in
            if proxy.size.height < ultraCompactHeightThreshold {
                CompactAnalyzingSummaryView(
                    message: message,
                    imageLoadProgress: imageLoadProgress,
                    stages: stages,
                    activeStageIndex: activeStageIndex,
                    progress: progress,
                    canContinueInAlbum: canContinueInAlbum,
                    onContinueInAlbum: onContinueInAlbum
                )
            } else if proxy.size.height < regularHeightThreshold {
                BalancedCompactAnalyzingSummaryView(
                    message: message,
                    imageLoadProgress: imageLoadProgress,
                    stages: stages,
                    activeStageIndex: activeStageIndex,
                    progress: progress,
                    canContinueInAlbum: canContinueInAlbum,
                    onContinueInAlbum: onContinueInAlbum
                )
            } else {
                regularContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var regularContent: some View {
        VStack(alignment: .leading, spacing: 22) {
            ZStack(alignment: .bottomTrailing) {
                Image("LaunchAppIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 124, height: 124)
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .shadow(color: SantagoTheme.deepGreen.opacity(0.16), radius: 18, y: 9)

                Image(systemName: "icloud.and.arrow.down")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 44, height: 44)
                    .background(SantagoTheme.softWhite)
                    .clipShape(Circle())
                    .overlay {
                        Circle()
                            .stroke(.white.opacity(0.82), lineWidth: 1)
                    }
                    .shadow(color: SantagoTheme.albumShadow.opacity(0.9), radius: 10, y: 5)
                    .offset(x: 8, y: 8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 176)

            VStack(alignment: .leading, spacing: 8) {
                Text("산행 앨범을 정리하는 중이에요")
                    .font(.title2.bold())
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            AnalysisProgressBar(progress: progress)

            if canContinueInAlbum, let onContinueInAlbum {
                Button(action: onContinueInAlbum) {
                    Label("앨범 보면서 기다리기", systemImage: "rectangle.stack.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SantagoSecondaryButtonStyle())
                .accessibilityHint("앨범 홈으로 이동하고 진행 상태는 하단에서 계속 확인해요")

                BackgroundProgressNotice()
            }

            VStack(spacing: 10) {
                ForEach(Array(stages.enumerated()), id: \.element.id) { index, stage in
                    AnalysisProgressStageRow(
                        stage: stage,
                        state: rowState(for: index),
                        progressText: progressText(for: stage)
                    )
                }
            }
        }
        .padding(24)
        .frame(maxWidth: 390)
        .santagoCard(cornerRadius: 34)
        .padding(24)
    }

    private var progress: Double {
        guard !stages.isEmpty else {
            return 0.12
        }

        if activeStageIndex == 2, let imageLoadProgress {
            return min(0.88, max(0.58, 0.58 + imageLoadProgress.fraction * 0.30))
        }

        return min(0.92, (Double(activeStageIndex) + 0.58) / Double(stages.count))
    }

    private func rowState(for index: Int) -> AnalysisProgressStageRow.State {
        if index < activeStageIndex {
            return .completed
        }

        if index == activeStageIndex {
            return .active
        }

        return .pending
    }

    private func progressText(for stage: AnalysisProgressStage) -> String? {
        guard stage.id == "icloud" else {
            return nil
        }

        return imageLoadProgress?.displayText
    }
}

private struct AnalysisProgressStage: Identifiable {
    let id: String
    let icon: String
    let title: String
    let description: String

    static let defaultStages = [
        AnalysisProgressStage(
            id: "metadata",
            icon: "calendar.badge.clock",
            title: "사진 정보 확인",
            description: "촬영 날짜와 위치를 읽고 있어요"
        ),
        AnalysisProgressStage(
            id: "grouping",
            icon: "mountain.2.fill",
            title: "산행 앨범 정리",
            description: "산 이름과 가까운 날짜로 묶는 중이에요"
        ),
        AnalysisProgressStage(
            id: "icloud",
            icon: "icloud.and.arrow.down",
            title: "iCloud에서 불러오기",
            description: "앨범에 담길 미리보기 이미지를 준비해요"
        ),
        AnalysisProgressStage(
            id: "cache",
            icon: "square.stack.3d.up.fill",
            title: "앨범 미리보기 저장",
            description: "다음에는 더 빠르게 열리도록 정리해요"
        )
    ]

    static func activeIndex(for message: String) -> Int {
        if message.contains("iCloud") || message.contains("불러") || message.contains("다운로드") {
            return 2
        }

        if message.contains("캐시") || message.contains("저장") || message.contains("미리보기") {
            return 3
        }

        if message.contains("명산") || message.contains("근처") || message.contains("앨범") || message.contains("정리") {
            return 1
        }

        return 0
    }
}

private struct AnalysisProgressBar: View {
    let progress: Double
    private let height: CGFloat = 12

    var body: some View {
        GeometryReader { proxy in
            let clampedProgress = min(max(progress, 0), 1)
            let fillWidth = proxy.size.width * clampedProgress

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(SantagoTheme.mist.opacity(0.78))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                SantagoTheme.deepGreen,
                                SantagoTheme.sage
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: fillWidth)
            }
        }
        .frame(height: height)
        .overlay {
            Capsule()
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
        .accessibilityLabel("앨범 분석 진행률")
        .accessibilityValue("\(Int((progress * 100).rounded()))퍼센트")
    }
}

private struct BackgroundProgressNotice: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "clock.fill")
                .font(.footnote.weight(.bold))
                .padding(.top, 1)

            Text("앱을 나가도 준비를 이어가요. 다시 열면 진행 상황을 확인할 수 있어요.")
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(SantagoTheme.deepGreen)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SantagoTheme.mist.opacity(0.54))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }
}

private struct AnalysisProgressStageRow: View {
    enum State {
        case completed
        case active
        case pending
    }

    let stage: AnalysisProgressStage
    let state: State
    var progressText: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(iconBackground)
                    .frame(width: 36, height: 36)

                Image(systemName: iconName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(iconColor)
            }
            .padding(.top, 1)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(stage.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(titleColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.86)

                    Spacer(minLength: 6)

                    trailingBadge
                }

                Text(stage.description)
                    .font(.footnote)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(rowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(state == .pending ? 0.42 : 0.72), lineWidth: 1)
        }
    }

    private var iconName: String {
        state == .completed ? "checkmark" : stage.icon
    }

    private var iconBackground: Color {
        switch state {
        case .completed:
            return SantagoTheme.sage
        case .active:
            return SantagoTheme.softWhite
        case .pending:
            return SantagoTheme.mist.opacity(0.72)
        }
    }

    private var iconColor: Color {
        switch state {
        case .completed:
            return .white
        case .active:
            return SantagoTheme.deepGreen
        case .pending:
            return SantagoTheme.mutedText.opacity(0.62)
        }
    }

    private var titleColor: Color {
        state == .pending ? SantagoTheme.ink.opacity(0.56) : SantagoTheme.ink
    }

    private var rowBackground: Color {
        switch state {
        case .completed:
            return SantagoTheme.softWhite.opacity(0.72)
        case .active:
            return SantagoTheme.sky.opacity(0.26)
        case .pending:
            return .white.opacity(0.42)
        }
    }

    @ViewBuilder
    private var trailingBadge: some View {
        if let progressText {
            Text(progressText)
                .font(.caption2.weight(.heavy))
                .foregroundStyle(SantagoTheme.deepGreen)
                .monospacedDigit()
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(SantagoTheme.meadow.opacity(state == .pending ? 0.28 : 0.45))
                .clipShape(Capsule())
        } else if state == .active {
            Text("진행 중")
                .font(.caption2.weight(.heavy))
                .foregroundStyle(SantagoTheme.deepGreen)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(SantagoTheme.meadow.opacity(0.45))
                .clipShape(Capsule())
        }
    }
}

private struct CompactAnalyzingSummaryView: View {
    let message: String
    var imageLoadProgress: AnalysisProgressCount?
    var stages = AnalysisProgressStage.defaultStages
    var activeStageIndex = 2
    var progress: Double?
    var canContinueInAlbum = false
    var onContinueInAlbum: (() -> Void)?

    var body: some View {
        GeometryReader { proxy in
            let isCompactHeight = proxy.size.height < 720

            ScrollView {
                VStack {
                    VStack(alignment: .leading, spacing: isCompactHeight ? 16 : 18) {
                        compactHeader(isCompactHeight: isCompactHeight)

                        CompactProgressSummaryCard(
                            progress: displayedProgress,
                            activeStage: stages[activeStageIndex],
                            completedCount: activeStageIndex,
                            totalCount: stages.count
                        )

                        CompactStageTimeline(
                            stages: stages,
                            activeStageIndex: activeStageIndex
                        )

                        CompactCurrentStageCard(
                            stage: stages[activeStageIndex],
                            progressText: imageLoadProgress?.displayText
                        )

                        if canContinueInAlbum, let onContinueInAlbum {
                            Button(action: onContinueInAlbum) {
                                Label("앨범 보면서 기다리기", systemImage: "rectangle.stack.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(SantagoSecondaryButtonStyle())
                            .accessibilityHint("앨범 홈으로 이동하고 진행 상태는 하단에서 계속 확인해요")
                        }
                    }
                    .padding(isCompactHeight ? 20 : 22)
                    .frame(maxWidth: 390)
                    .santagoCard(cornerRadius: isCompactHeight ? 28 : 32)
                    .padding(.horizontal, isCompactHeight ? 16 : 24)
                    .padding(.vertical, isCompactHeight ? 18 : 24)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: proxy.size.height, alignment: .center)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var displayedProgress: Double {
        if let progress {
            return progress
        }

        if let imageLoadProgress {
            return min(0.88, max(0.58, 0.58 + imageLoadProgress.fraction * 0.30))
        }

        return 0.68
    }

    private func compactHeader(isCompactHeight: Bool) -> some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                Image("LaunchAppIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(
                        width: isCompactHeight ? 84 : 88,
                        height: isCompactHeight ? 84 : 88
                    )
                    .clipShape(RoundedRectangle(cornerRadius: isCompactHeight ? 20 : 24, style: .continuous))
                    .shadow(color: SantagoTheme.deepGreen.opacity(0.14), radius: 14, y: 7)

                Image(systemName: "icloud.and.arrow.down")
                    .font(.system(size: isCompactHeight ? 13 : 15, weight: .bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(
                        width: isCompactHeight ? 34 : 36,
                        height: isCompactHeight ? 34 : 36
                    )
                    .background(SantagoTheme.softWhite)
                    .clipShape(Circle())
                    .overlay {
                        Circle()
                            .stroke(.white.opacity(0.82), lineWidth: 1)
                    }
                    .shadow(color: SantagoTheme.albumShadow.opacity(0.8), radius: 8, y: 4)
                    .offset(x: 5, y: 5)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("산행 앨범을 정리하는 중이에요")
                    .font(.title3.bold())
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.86)

                Text(message)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineSpacing(3)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct BalancedCompactAnalyzingSummaryView: View {
    let message: String
    var imageLoadProgress: AnalysisProgressCount?
    var stages = AnalysisProgressStage.defaultStages
    var activeStageIndex = 2
    var progress: Double?
    var canContinueInAlbum = false
    var onContinueInAlbum: (() -> Void)?

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    balancedHeader

                    CompactProgressSummaryCard(
                        progress: displayedProgress,
                        activeStage: stages[activeStageIndex],
                        completedCount: activeStageIndex,
                        totalCount: stages.count
                    )

                    CompactStageTimeline(
                        stages: stages,
                        activeStageIndex: activeStageIndex
                    )

                    CompactCurrentStageCard(
                        stage: stages[activeStageIndex],
                        progressText: imageLoadProgress?.displayText
                    )

                    if canContinueInAlbum, let onContinueInAlbum {
                        Button(action: onContinueInAlbum) {
                            Label("앨범 보면서 기다리기", systemImage: "rectangle.stack.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SantagoSecondaryButtonStyle())
                        .accessibilityHint("앨범 홈으로 이동하고 진행 상태는 하단에서 계속 확인해요")
                    }
                }
                .padding(24)
                .frame(maxWidth: 390)
                .frame(minHeight: max(0, proxy.size.height - 112), alignment: .center)
                .santagoCard(cornerRadius: 32)
                .padding(.horizontal, 22)
                .padding(.vertical, 28)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var displayedProgress: Double {
        if let progress {
            return progress
        }

        if let imageLoadProgress {
            return min(0.88, max(0.58, 0.58 + imageLoadProgress.fraction * 0.30))
        }

        return 0.68
    }

    private var balancedHeader: some View {
        VStack(spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                Image("LaunchAppIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 112, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .shadow(color: SantagoTheme.deepGreen.opacity(0.15), radius: 17, y: 8)

                Image(systemName: "icloud.and.arrow.down")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 42, height: 42)
                    .background(SantagoTheme.softWhite)
                    .clipShape(Circle())
                    .overlay {
                        Circle()
                            .stroke(.white.opacity(0.82), lineWidth: 1)
                    }
                    .shadow(color: SantagoTheme.albumShadow.opacity(0.82), radius: 9, y: 5)
                    .offset(x: 7, y: 7)
            }

            VStack(spacing: 6) {
                Text("산행 앨범을 정리하는 중이에요")
                    .font(.title2.bold())
                    .foregroundStyle(SantagoTheme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.86)

                Text(message)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SantagoTheme.mutedText)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
        .padding(.bottom, 2)
    }
}

private struct CompactProgressSummaryCard: View {
    let progress: Double
    let activeStage: AnalysisProgressStage
    let completedCount: Int
    let totalCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(completedCount + 1)/\(totalCount) 단계 진행 중")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(SantagoTheme.ink)

                    Text(activeStage.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }

                Spacer(minLength: 10)

                Text("\(Int((progress * 100).rounded()))%")
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .monospacedDigit()
            }

            AnalysisProgressBar(progress: progress)

            HStack(spacing: 8) {
                Image(systemName: "clock.fill")
                    .font(.caption.weight(.bold))

                Text("앱을 닫아도 준비를 이어가요")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.86)
            }
            .foregroundStyle(SantagoTheme.deepGreen)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SantagoTheme.mist.opacity(0.52))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(14)
        .background(.white.opacity(0.46))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.7), lineWidth: 1)
        }
    }
}

private struct CompactStageTimeline: View {
    let stages: [AnalysisProgressStage]
    let activeStageIndex: Int

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(Array(stages.enumerated()), id: \.element.id) { index, stage in
                CompactStageMarker(
                    label: shortLabel(for: stage),
                    icon: markerIcon(for: stage, index: index),
                    state: markerState(for: index)
                )
            }
        }
    }

    private func markerState(for index: Int) -> CompactStageMarker.State {
        if index < activeStageIndex {
            return .completed
        }

        if index == activeStageIndex {
            return .active
        }

        return .pending
    }

    private func markerIcon(for stage: AnalysisProgressStage, index: Int) -> String {
        index < activeStageIndex ? "checkmark" : stage.icon
    }

    private func shortLabel(for stage: AnalysisProgressStage) -> String {
        switch stage.id {
        case "metadata":
            return "사진"
        case "grouping":
            return "정리"
        case "icloud":
            return "iCloud"
        case "cache":
            return "저장"
        default:
            return stage.title
        }
    }
}

private struct CompactStageMarker: View {
    enum State {
        case completed
        case active
        case pending
    }

    let label: String
    let icon: String
    let state: State

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(background)
                    .frame(width: 32, height: 32)

                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(foreground)
            }

            Text(label)
                .font(.caption2.weight(.bold))
                .foregroundStyle(textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(rowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.white.opacity(state == .pending ? 0.4 : 0.68), lineWidth: 1)
        }
    }

    private var background: Color {
        switch state {
        case .completed:
            return SantagoTheme.sage
        case .active:
            return SantagoTheme.softWhite
        case .pending:
            return SantagoTheme.mist.opacity(0.72)
        }
    }

    private var foreground: Color {
        switch state {
        case .completed:
            return .white
        case .active:
            return SantagoTheme.deepGreen
        case .pending:
            return SantagoTheme.mutedText.opacity(0.58)
        }
    }

    private var textColor: Color {
        state == .pending ? SantagoTheme.ink.opacity(0.52) : SantagoTheme.ink
    }

    private var rowBackground: Color {
        switch state {
        case .completed:
            return SantagoTheme.softWhite.opacity(0.6)
        case .active:
            return SantagoTheme.sky.opacity(0.28)
        case .pending:
            return .white.opacity(0.36)
        }
    }
}

private struct CompactCurrentStageCard: View {
    let stage: AnalysisProgressStage
    var progressText: String?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: stage.icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(SantagoTheme.deepGreen)
                .frame(width: 42, height: 42)
                .background(SantagoTheme.softWhite)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(stage.title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(SantagoTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.86)

                    Spacer(minLength: 6)

                    Text(progressText ?? "진행 중")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .monospacedDigit()
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(SantagoTheme.meadow.opacity(0.45))
                        .clipShape(Capsule())
                }

                Text(stage.description)
                    .font(.footnote)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(SantagoTheme.sky.opacity(0.22))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
    }
}

#Preview("Analyzing View") {
    SantagoPreviewFixtures.canvas {
        AnalyzingView(
            message: "iCloud에서 앨범 미리보기를 불러오는 중이에요",
            imageLoadProgress: AnalysisProgressCount(completedCount: 8, totalCount: 64),
            canContinueInAlbum: true
        )
    }
}

#Preview("Ultra Compact Analyzing - iPhone SE") {
    SantagoPreviewFixtures.canvas {
        CompactAnalyzingSummaryView(
            message: "iCloud에서 앨범 미리보기를 불러오는 중이에요",
            imageLoadProgress: AnalysisProgressCount(completedCount: 8, totalCount: 64)
        )
    }
    .frame(width: 375, height: 667)
}

#Preview("Balanced Compact Analyzing - 13 mini") {
    SantagoPreviewFixtures.canvas {
        BalancedCompactAnalyzingSummaryView(
            message: "iCloud에서 앨범 미리보기를 불러오는 중이에요",
            imageLoadProgress: AnalysisProgressCount(completedCount: 8, totalCount: 64),
            canContinueInAlbum: true
        )
    }
    .frame(width: 375, height: 812)
}

#Preview("Progress Components") {
    SantagoPreviewFixtures.scrollCanvas {
        AnalysisProgressBar(progress: 0.62)

        AnalysisProgressStageRow(
            stage: AnalysisProgressStage.defaultStages[0],
            state: .completed
        )
        AnalysisProgressStageRow(
            stage: AnalysisProgressStage.defaultStages[1],
            state: .active
        )
        AnalysisProgressStageRow(
            stage: AnalysisProgressStage.defaultStages[2],
            state: .active,
            progressText: "8/64"
        )
    }
}
