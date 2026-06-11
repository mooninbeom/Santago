import CoreLocation
import CryptoKit
import SwiftUI
import UIKit

struct HikeCandidateLabView: View {
    let model: HikeLibraryModel

    @State private var extraction: HikeCandidateExperimentResult?
    @State private var isExtracting = false
    @State private var errorMessage: String?
    @State private var selectedCandidate: HikeCandidateExperimentItem?
    @State private var selectedPhotoIDsByCandidateID: [UUID: Set<String>] = [:]
    @State private var acceptedCandidateIDs: Set<UUID> = []
    @State private var rejectedCandidateIDs: Set<UUID> = []
    @State private var excludedCandidateIDs: Set<UUID> = []
    @State private var metadataExportFile: HikeCandidateMetadataExportFile?

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        HikeCandidateLabHero(
                            isExtracting: isExtracting,
                            hasResult: extraction != nil,
                            onExtract: {
                                Task {
                                    await extractCandidates()
                                }
                            }
                        )

                        if let errorMessage {
                            HikeCandidateLabMessageCard(
                                icon: "exclamationmark.triangle.fill",
                                title: "후보를 추출하지 못했어요",
                                message: errorMessage,
                                tint: SantagoTheme.peach
                            )
                        }

                        if isExtracting {
                            HikeCandidateLabLoadingCard()
                        }

                        if let extraction {
                            HikeCandidateLabSummaryCard(
                                extraction: extraction,
                                acceptedCount: acceptedCandidateIDs.count,
                                excludedCount: excludedCandidateIDs.count + rejectedCandidateIDs.count
                            )

                            if !acceptedCandidates(in: extraction).isEmpty {
                                HikeCandidateLabSection(title: "실험 앨범", subtitle: "이 탭 안에서만 추가한 후보예요") {
                                    ForEach(acceptedCandidates(in: extraction)) { item in
                                        HikeCandidateLabCard(
                                            model: model,
                                            item: item,
                                            selectedPhotoCount: selectedPhotoIDs(for: item).count,
                                            accessoryTitle: "검토",
                                            onTap: { selectedCandidate = item },
                                            onExportMetadata: { exportMetadata(for: item) }
                                        )
                                    }
                                }
                            }

                            HikeCandidateLabSection(title: "확인이 필요한 산행 후보", subtitle: "자동 생성하기 애매한 후보만 먼저 확인해요") {
                                let items = reviewCandidates(in: extraction)
                                if items.isEmpty {
                                    HikeCandidateLabMessageCard(
                                        icon: "checkmark.seal.fill",
                                        title: "검토할 후보가 없어요",
                                        message: "현재 기준으로는 자동 생성 가능하거나 제외한 후보만 있어요.",
                                        tint: SantagoTheme.sage
                                    )
                                } else {
                                    ForEach(items) { item in
                                        HikeCandidateLabCard(
                                            model: model,
                                            item: item,
                                            selectedPhotoCount: selectedPhotoIDs(for: item).count,
                                            accessoryTitle: "검토하기",
                                            onTap: { selectedCandidate = item },
                                            onExportMetadata: { exportMetadata(for: item) }
                                        )
                                    }
                                }
                            }

                            HikeCandidateLabSection(title: "자동 생성 가능", subtitle: "신뢰도가 높은 후보예요. 아직 메인 앨범에는 저장하지 않아요") {
                                let items = autoReadyCandidates(in: extraction)
                                if items.isEmpty {
                                    HikeCandidateLabMessageCard(
                                        icon: "scope",
                                        title: "자동 생성 가능한 후보가 없어요",
                                        message: "도심형 산은 기준을 더 엄격하게 적용하고 있어요.",
                                        tint: SantagoTheme.mutedText
                                    )
                                } else {
                                    ForEach(items) { item in
                                        HikeCandidateLabCard(
                                            model: model,
                                            item: item,
                                            selectedPhotoCount: selectedPhotoIDs(for: item).count,
                                            accessoryTitle: acceptedCandidateIDs.contains(item.id) ? "추가됨" : "검토",
                                            onTap: { selectedCandidate = item },
                                            onExportMetadata: { exportMetadata(for: item) }
                                        )
                                    }
                                }
                            }

                            HikeCandidateLabSection(title: "낮은 신뢰 후보", subtitle: "오탐 패턴을 확인하고 위치 제외를 테스트해요") {
                                let items = lowConfidenceCandidates(in: extraction)
                                if items.isEmpty {
                                    HikeCandidateLabMessageCard(
                                        icon: "checkmark.circle.fill",
                                        title: "낮은 신뢰 후보가 없어요",
                                        message: "이번 추출에서는 대부분 검토 가능 기준 이상이에요.",
                                        tint: SantagoTheme.sage
                                    )
                                } else {
                                    ForEach(items) { item in
                                        HikeCandidateLabCard(
                                            model: model,
                                            item: item,
                                            selectedPhotoCount: selectedPhotoIDs(for: item).count,
                                            accessoryTitle: "확인",
                                            onTap: { selectedCandidate = item },
                                            onExportMetadata: { exportMetadata(for: item) }
                                        )
                                    }
                                }
                            }

                            let excludedItems = excludedCandidates(in: extraction)
                            if !excludedItems.isEmpty {
                                HikeCandidateLabSection(title: "아니에요 / 위치 제외", subtitle: "이번 실험에서 제외한 후보예요") {
                                    ForEach(excludedItems) { item in
                                        HikeCandidateLabCard(
                                            model: model,
                                            item: item,
                                            selectedPhotoCount: selectedPhotoIDs(for: item).count,
                                            accessoryTitle: "다시 보기",
                                            onTap: { selectedCandidate = item },
                                            onExportMetadata: { exportMetadata(for: item) }
                                        )
                                        .opacity(0.72)
                                    }
                                }
                            }
                        } else if !isExtracting {
                            HikeCandidateLabMessageCard(
                                icon: "wand.and.stars",
                                title: "이 탭에서만 새 기준을 테스트해요",
                                message: "버튼을 누르면 사진을 다시 읽고, 산행 후보를 신뢰도 기준으로 나눠 보여줘요.",
                                tint: SantagoTheme.deepGreen
                            )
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
            .navigationTitle("후보 실험")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selectedCandidate) { item in
                HikeCandidateReviewSheet(
                    model: model,
                    item: item,
                    selectedPhotoIDs: Binding(
                        get: { selectedPhotoIDs(for: item) },
                        set: { selectedPhotoIDsByCandidateID[item.id] = $0 }
                    ),
                    isAccepted: acceptedCandidateIDs.contains(item.id),
                    isRejected: rejectedCandidateIDs.contains(item.id),
                    isExcluded: excludedCandidateIDs.contains(item.id),
                    onAccept: {
                        acceptedCandidateIDs.insert(item.id)
                        rejectedCandidateIDs.remove(item.id)
                        excludedCandidateIDs.remove(item.id)
                    },
                    onReject: {
                        rejectedCandidateIDs.insert(item.id)
                        acceptedCandidateIDs.remove(item.id)
                    },
                    onExclude: {
                        excludedCandidateIDs.insert(item.id)
                        acceptedCandidateIDs.remove(item.id)
                    }
                )
            }
            .sheet(item: $metadataExportFile) { file in
                HikeCandidateMetadataShareSheet(activityItems: [file.url])
            }
        }
    }

    private func extractCandidates() async {
        isExtracting = true
        errorMessage = nil
        selectedCandidate = nil
        acceptedCandidateIDs = []
        rejectedCandidateIDs = []
        excludedCandidateIDs = []

        do {
            let result = try await model.extractExperimentalHikeCandidates()
            extraction = result
            selectedPhotoIDsByCandidateID = Dictionary(
                uniqueKeysWithValues: result.candidates.map {
                    ($0.id, Set($0.record.photoLocalIdentifiers))
                }
            )
        } catch {
            extraction = nil
            errorMessage = error.localizedDescription
        }

        isExtracting = false
    }

    private func exportMetadata(for item: HikeCandidateExperimentItem) {
        do {
            metadataExportFile = try HikeCandidateMetadataExporter.makeExportFile(
                for: item,
                selectedPhotoIDs: selectedPhotoIDs(for: item)
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func selectedPhotoIDs(for item: HikeCandidateExperimentItem) -> Set<String> {
        selectedPhotoIDsByCandidateID[item.id] ?? Set(item.record.photoLocalIdentifiers)
    }

    private func acceptedCandidates(in extraction: HikeCandidateExperimentResult) -> [HikeCandidateExperimentItem] {
        extraction.candidates.filter { acceptedCandidateIDs.contains($0.id) }
    }

    private func reviewCandidates(in extraction: HikeCandidateExperimentResult) -> [HikeCandidateExperimentItem] {
        extraction.candidates.filter {
            $0.decision == .needsReview
                && !acceptedCandidateIDs.contains($0.id)
                && !rejectedCandidateIDs.contains($0.id)
                && !excludedCandidateIDs.contains($0.id)
        }
    }

    private func autoReadyCandidates(in extraction: HikeCandidateExperimentResult) -> [HikeCandidateExperimentItem] {
        extraction.candidates.filter {
            $0.decision == .autoReady
                && !rejectedCandidateIDs.contains($0.id)
                && !excludedCandidateIDs.contains($0.id)
        }
    }

    private func excludedCandidates(in extraction: HikeCandidateExperimentResult) -> [HikeCandidateExperimentItem] {
        extraction.candidates.filter {
            rejectedCandidateIDs.contains($0.id) || excludedCandidateIDs.contains($0.id)
        }
    }

    private func lowConfidenceCandidates(in extraction: HikeCandidateExperimentResult) -> [HikeCandidateExperimentItem] {
        extraction.candidates.filter {
            $0.decision == .lowConfidence
                && !acceptedCandidateIDs.contains($0.id)
                && !rejectedCandidateIDs.contains($0.id)
                && !excludedCandidateIDs.contains($0.id)
        }
    }
}

private struct HikeCandidateLabHero: View {
    let isExtracting: Bool
    let hasResult: Bool
    let onExtract: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 16) {
                ZStack {
                    Circle()
                        .fill(SantagoTheme.mist)
                        .frame(width: 58, height: 58)

                    Image(systemName: "checklist.checked")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("산행 후보 실험실")
                        .font(.system(.title2, design: .rounded, weight: .heavy))
                        .foregroundStyle(SantagoTheme.ink)

                    Text("메인 앨범은 그대로 두고, 새 기준으로 후보를 추출해 검토해요.")
                        .font(.subheadline)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button(action: onExtract) {
                Label(hasResult ? "후보 다시 추출하기" : "후보 추출하기", systemImage: "arrow.clockwise")
            }
            .buttonStyle(SantagoPrimaryButtonStyle())
            .disabled(isExtracting)
            .opacity(isExtracting ? 0.6 : 1)
        }
        .padding(22)
        .santagoCard(cornerRadius: 28)
    }
}

private struct HikeCandidateLabSummaryCard: View {
    let extraction: HikeCandidateExperimentResult
    let acceptedCount: Int
    let excludedCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("이번 추출 결과")
                .font(.headline.weight(.heavy))
                .foregroundStyle(SantagoTheme.ink)

            HStack(spacing: 10) {
                HikeCandidateLabStat(title: "후보", value: "\(extraction.candidates.count)")
                HikeCandidateLabStat(title: "검토", value: "\(extraction.needsReviewCount)")
                HikeCandidateLabStat(title: "추가", value: "\(acceptedCount)")
                HikeCandidateLabStat(title: "제외", value: "\(excludedCount)")
            }

            Text("전체 \(extraction.totalPhotoCount.formatted())장 중 위치로 매칭된 사진 \(extraction.matchedPhotoCount.formatted())장을 실험 기준으로 다시 나눴어요.")
                .font(.footnote)
                .foregroundStyle(SantagoTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .santagoCard(cornerRadius: 24, shadowOpacity: 0.65)
    }
}

private struct HikeCandidateLabStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value)
                .font(.headline.weight(.heavy))
                .foregroundStyle(SantagoTheme.ink)
                .monospacedDigit()

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(SantagoTheme.softWhite.opacity(0.74))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct HikeCandidateLabSection<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(SantagoTheme.ink)

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
            }

            content
        }
    }
}

private struct HikeCandidateLabCard: View {
    let model: any AlbumImageLoading
    let item: HikeCandidateExperimentItem
    let selectedPhotoCount: Int
    let accessoryTitle: String
    let onTap: () -> Void
    let onExportMetadata: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onTap) {
                HStack(spacing: 14) {
                    ZStack(alignment: .bottomTrailing) {
                        PhotoThumbnailView(
                            model: model,
                            localIdentifier: item.record.coverPhotoID,
                            targetSize: CGSize(width: 180, height: 180)
                        )
                        .frame(width: 86, height: 86)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                        Text("\(item.score)")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(item.decision.tint)
                            .clipShape(Capsule())
                            .offset(x: 6, y: 7)
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            Text(item.record.mountain.albumDisplayName)
                                .font(.headline.weight(.heavy))
                                .foregroundStyle(SantagoTheme.ink)
                                .lineLimit(1)

                            HikeCandidateDecisionPill(decision: item.decision)
                        }

                        Text(item.primaryReason)
                            .font(.subheadline)
                            .foregroundStyle(SantagoTheme.mutedText)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        Text("\(selectedPhotoCount)장 선택 · \(item.durationText)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(SantagoTheme.deepGreen)
                    }

                    Spacer(minLength: 8)

                    Text(accessoryTitle)
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(SantagoTheme.mist.opacity(0.82))
                        .clipShape(Capsule())
                }
                .padding(14)
            }
            .buttonStyle(.plain)

            Divider()
                .padding(.horizontal, 14)
                .opacity(0.45)

            HStack {
                Text("사진 원본 없이 판단 메타데이터만 공유해요")
                    .font(.caption)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Spacer(minLength: 10)

                Button(action: onExportMetadata) {
                    Label("메타데이터", systemImage: "square.and.arrow.up")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(SantagoTheme.mist.opacity(0.82))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
        }
        .background(SantagoTheme.cardGradient)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
        .shadow(color: SantagoTheme.albumShadow.opacity(0.65), radius: 18, y: 9)
    }
}

private struct HikeCandidateReviewSheet: View {
    let model: any AlbumImageLoading
    let item: HikeCandidateExperimentItem
    @Binding var selectedPhotoIDs: Set<String>
    let isAccepted: Bool
    let isRejected: Bool
    let isExcluded: Bool
    let onAccept: () -> Void
    let onReject: () -> Void
    let onExclude: () -> Void

    @Environment(\.dismiss) private var dismiss

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HikeCandidateReviewHeader(item: item)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("왜 후보로 봤나요?")
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(SantagoTheme.ink)

                        ForEach(item.reasons, id: \.self) { reason in
                            Label(reason, systemImage: "checkmark.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(SantagoTheme.mutedText)
                        }
                    }
                    .padding(18)
                    .santagoCard(cornerRadius: 22, shadowOpacity: 0.55)

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("앨범에 넣을 사진")
                                .font(.headline.weight(.heavy))
                                .foregroundStyle(SantagoTheme.ink)

                            Spacer()

                            Text("\(selectedPhotoIDs.count)/\(item.record.photoCount)")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(SantagoTheme.deepGreen)
                                .monospacedDigit()
                        }

                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(Array(item.record.photoLocalIdentifiers.prefix(24)), id: \.self) { localIdentifier in
                                HikeCandidateSelectablePhoto(
                                    model: model,
                                    localIdentifier: localIdentifier,
                                    isSelected: selectedPhotoIDs.contains(localIdentifier)
                                ) {
                                    toggle(localIdentifier)
                                }
                            }
                        }

                        if item.record.photoCount > 24 {
                            Text("먼저 24장만 보여줘요. 전체 선택 상태는 유지돼요.")
                                .font(.caption)
                                .foregroundStyle(SantagoTheme.mutedText)
                        }
                    }
                    .padding(18)
                    .santagoCard(cornerRadius: 22, shadowOpacity: 0.55)

                    VStack(spacing: 10) {
                        Button {
                            onAccept()
                            dismiss()
                        } label: {
                            Label(isAccepted ? "실험 앨범에 추가됨" : "선택한 사진으로 앨범 만들기", systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(SantagoPrimaryButtonStyle())
                        .disabled(selectedPhotoIDs.isEmpty)

                        HStack(spacing: 10) {
                            Button {
                                onReject()
                                dismiss()
                            } label: {
                                Text(isRejected ? "아니에요 처리됨" : "이번 후보만 아니에요")
                            }
                            .buttonStyle(SantagoSecondaryButtonStyle())

                            Button {
                                onExclude()
                                dismiss()
                            } label: {
                                Text(isExcluded ? "위치 제외됨" : "이 위치 제외")
                            }
                            .buttonStyle(SantagoSecondaryButtonStyle())
                        }
                    }
                }
                .padding(20)
            }
            .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle(item.record.mountain.albumDisplayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func toggle(_ localIdentifier: String) {
        if selectedPhotoIDs.contains(localIdentifier) {
            selectedPhotoIDs.remove(localIdentifier)
        } else {
            selectedPhotoIDs.insert(localIdentifier)
        }
    }
}

private struct HikeCandidateReviewHeader: View {
    let item: HikeCandidateExperimentItem

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle()
                        .stroke(item.decision.tint.opacity(0.24), lineWidth: 10)
                        .frame(width: 86, height: 86)

                    Text("\(item.score)")
                        .font(.system(.title, design: .rounded, weight: .heavy))
                        .foregroundStyle(item.decision.tint)
                        .monospacedDigit()
                }

                VStack(alignment: .leading, spacing: 8) {
                    HikeCandidateDecisionPill(decision: item.decision)

                    Text(item.decision.detail)
                        .font(.subheadline)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 10) {
                HikeCandidateSignalChip(title: "\(item.record.photoCount)장", icon: "photo.on.rectangle")
                HikeCandidateSignalChip(title: item.durationText, icon: "clock")
                HikeCandidateSignalChip(title: item.movementText, icon: "figure.hiking")
            }
        }
        .padding(18)
        .santagoCard(cornerRadius: 24)
    }
}

private struct HikeCandidateSelectablePhoto: View {
    let model: any AlbumImageLoading
    let localIdentifier: String
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            ZStack(alignment: .topTrailing) {
                PhotoThumbnailView(
                    model: model,
                    localIdentifier: localIdentifier,
                    targetSize: CGSize(width: 180, height: 180)
                )
                .aspectRatio(1, contentMode: .fill)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(isSelected ? SantagoTheme.deepGreen : .white.opacity(0.72), lineWidth: isSelected ? 3 : 1)
                }

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(isSelected ? SantagoTheme.deepGreen : .white)
                    .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
                    .padding(8)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct HikeCandidateDecisionPill: View {
    let decision: HikeCandidateExperimentDecision

    var body: some View {
        Text(decision.title)
            .font(.caption.weight(.heavy))
            .foregroundStyle(decision.tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(decision.tint.opacity(0.12))
            .clipShape(Capsule())
    }
}

private struct HikeCandidateSignalChip: View {
    let title: String
    let icon: String

    var body: some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.bold))
            .foregroundStyle(SantagoTheme.deepGreen)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(SantagoTheme.mist.opacity(0.78))
            .clipShape(Capsule())
    }
}

private struct HikeCandidateLabMessageCard: View {
    let icon: String
    let title: String
    let message: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: icon)
                .font(.title3.weight(.bold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(SantagoTheme.ink)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .santagoCard(cornerRadius: 22, shadowOpacity: 0.55)
    }
}

private struct HikeCandidateLabLoadingCard: View {
    var body: some View {
        HStack(spacing: 14) {
            ProgressView()
                .tint(SantagoTheme.deepGreen)

            VStack(alignment: .leading, spacing: 5) {
                Text("후보를 추출하는 중이에요")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(SantagoTheme.ink)

                Text("사진 위치와 날짜를 다시 읽고, 실험 기준으로 점수화해요.")
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
            }
        }
        .padding(18)
        .santagoCard(cornerRadius: 22, shadowOpacity: 0.55)
    }
}

private struct HikeCandidateMetadataExportFile: Identifiable {
    let id = UUID()
    let url: URL
}

private struct HikeCandidateMetadataShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private enum HikeCandidateMetadataExporter {
    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let fileDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter
    }()

    static func makeExportFile(
        for item: HikeCandidateExperimentItem,
        selectedPhotoIDs: Set<String>
    ) throws -> HikeCandidateMetadataExportFile {
        let payload = HikeCandidateMetadataPayload(item: item, selectedPhotoIDs: selectedPhotoIDs)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(payload)
        let fileName = "santago-candidate-\(item.record.mountain.id)-\(fileDateFormatter.string(from: Date())).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)

        try data.write(to: url, options: .atomic)
        return HikeCandidateMetadataExportFile(url: url)
    }

    private static func hashedIdentifier(_ identifier: String) -> String {
        let digest = SHA256.hash(data: Data(identifier.utf8))
        return digest.prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    private static func rounded(_ value: Double?, digits: Int = 6) -> Double? {
        guard let value else {
            return nil
        }

        let scale = pow(10, Double(digits))
        return (value * scale).rounded() / scale
    }

    private struct HikeCandidateMetadataPayload: Encodable {
        let exportedAt: String
        let schemaVersion: Int
        let candidate: Candidate
        let photos: [Photo]

        init(item: HikeCandidateExperimentItem, selectedPhotoIDs: Set<String>) {
            exportedAt = isoFormatter.string(from: Date())
            schemaVersion = 1
            candidate = Candidate(item: item, selectedPhotoIDs: selectedPhotoIDs)
            photos = item.photos.enumerated().map { index, photo in
                Photo(
                    index: index,
                    photoIDHash: hashedIdentifier(photo.id),
                    creationDate: photo.creationDate.map { isoFormatter.string(from: $0) },
                    latitude: rounded(photo.coordinate?.latitude),
                    longitude: rounded(photo.coordinate?.longitude),
                    distanceToPeakMeters: photo.coordinate.map {
                        Int($0.location.distance(from: item.record.mountain.coordinate.location).rounded())
                    },
                    isSelected: selectedPhotoIDs.contains(photo.id)
                )
            }
        }
    }

    private struct Candidate: Encodable {
        let mountainID: String
        let mountainName: String
        let decision: String
        let score: Int
        let autoThreshold: Int
        let reviewThreshold: Int
        let isUrbanSensitive: Bool
        let photoCount: Int
        let selectedPhotoCount: Int
        let durationMinutes: Int
        let movementMeters: Int
        let minSummitDistanceMeters: Int?
        let startDate: String
        let endDate: String
        let reasons: [String]

        init(item: HikeCandidateExperimentItem, selectedPhotoIDs: Set<String>) {
            mountainID = item.record.mountain.id
            mountainName = item.record.mountain.albumDisplayName
            decision = item.decision.title
            score = item.score
            autoThreshold = item.isUrbanSensitive ? 77 : 70
            reviewThreshold = item.isUrbanSensitive ? 48 : 42
            isUrbanSensitive = item.isUrbanSensitive
            photoCount = item.record.photoCount
            selectedPhotoCount = selectedPhotoIDs.count
            durationMinutes = item.durationMinutes
            movementMeters = Int(item.movementMeters.rounded())
            minSummitDistanceMeters = item.minSummitDistanceMeters.map { Int($0.rounded()) }
            startDate = isoFormatter.string(from: item.record.startDate)
            endDate = isoFormatter.string(from: item.record.endDate)
            reasons = item.reasons
        }
    }

    private struct Photo: Encodable {
        let index: Int
        let photoIDHash: String
        let creationDate: String?
        let latitude: Double?
        let longitude: Double?
        let distanceToPeakMeters: Int?
        let isSelected: Bool
    }
}

enum HikeCandidateExperimentError: LocalizedError {
    case photoPermissionDenied

    var errorDescription: String? {
        switch self {
        case .photoPermissionDenied:
            return "사진 접근을 허용해야 후보를 추출할 수 있어요."
        }
    }
}

private extension HikeCandidateExperimentDecision {
    var tint: Color {
        switch self {
        case .autoReady:
            return SantagoTheme.deepGreen
        case .needsReview:
            return SantagoTheme.peach
        case .lowConfidence:
            return SantagoTheme.mutedText
        }
    }
}

#Preview("Hike Candidate Lab") {
    HikeCandidateLabView(model: SantagoPreviewFixtures.model())
}
