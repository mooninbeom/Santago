import SwiftUI

struct HikeCandidateInboxView: View {
    let model: HikeLibraryModel
    @State private var selectedCandidate: HikeCandidateExperimentItem?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HikeCandidateInboxHeader(
                    pendingCount: model.pendingHikeCandidates.count,
                    archivedCount: model.autoArchivedCandidateCount
                )

                if model.pendingHikeCandidates.isEmpty {
                    HikeCandidateInboxEmptyState()
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(model.pendingHikeCandidates) { item in
                            HikeCandidateInboxCard(model: model, item: item) {
                                selectedCandidate = item
                            }
                        }
                    }
                }
            }
            .padding(20)
            .padding(.bottom, 34)
        }
        .scrollIndicators(.hidden)
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("후보 확인")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedCandidate) { item in
            HikeCandidateDecisionSheet(model: model, item: item)
        }
    }
}

private struct HikeCandidateInboxHeader: View {
    let pendingCount: Int
    let archivedCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "checklist.checked")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 42, height: 42)
                    .background(SantagoTheme.mist.opacity(0.86))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 5) {
                    Text("앨범에 넣기 전 한 번만 확인해요")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(SantagoTheme.ink)

                    Text("보관한 후보는 내 정보의 보관한 앨범에 모아뒀어요.")
                        .font(.subheadline)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 10) {
                HikeCandidateInboxStat(title: "확인", value: "\(pendingCount)")
                HikeCandidateInboxStat(title: "보관", value: "\(archivedCount)")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .santagoCard(cornerRadius: 28, shadowOpacity: 0.68)
    }
}

private struct HikeCandidateInboxStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value)
                .font(.headline.weight(.heavy))
                .foregroundStyle(SantagoTheme.deepGreen)
                .monospacedDigit()

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.58))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct HikeCandidateInboxCard: View {
    let model: HikeLibraryModel
    let item: HikeCandidateExperimentItem
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                PhotoThumbnailView(
                    model: model,
                    localIdentifier: item.record.coverPhotoID,
                    targetSize: CGSize(width: 180, height: 180)
                )
                .frame(width: 78, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Text(item.record.mountain.albumDisplayName)
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(SantagoTheme.ink)
                            .lineLimit(1)

                        Text(item.decision.title)
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(SantagoTheme.deepGreen)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(SantagoTheme.mist.opacity(0.86))
                            .clipShape(Capsule())
                    }

                    Text(item.primaryReason)
                        .font(.subheadline)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 8) {
                        HikeCandidateSignalText("\(item.record.photoCount)장")
                        HikeCandidateSignalText(item.durationText)
                        HikeCandidateSignalText(item.movementText)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.mutedText)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SantagoTheme.cardGradient)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: SantagoTheme.albumShadow.opacity(0.48), radius: 12, y: 7)
        }
        .buttonStyle(.plain)
    }
}

private struct HikeCandidateSignalText: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(SantagoTheme.deepGreen)
            .lineLimit(1)
    }
}

private struct HikeCandidateDecisionSheet: View {
    let model: HikeLibraryModel
    let item: HikeCandidateExperimentItem
    @Environment(\.dismiss) private var dismiss
    @State private var selectedPhotoIDs: Set<String>
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(model: HikeLibraryModel, item: HikeCandidateExperimentItem) {
        self.model = model
        self.item = item
        _selectedPhotoIDs = State(initialValue: Set(item.record.photoLocalIdentifiers))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HikeCandidateDecisionHeader(item: item)
                    HikeCandidateReasonCard(item: item)
                    HikeCandidatePhotoSelectionGrid(
                        model: model,
                        photos: item.photos,
                        selectedPhotoIDs: $selectedPhotoIDs
                    )
                }
                .padding(20)
                .padding(.bottom, 110)
            }
            .scrollIndicators(.hidden)
            .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("\(item.record.mountain.albumDisplayName) 후보")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기") {
                        dismiss()
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 12) {
                    Button {
                        archiveCandidate()
                    } label: {
                        Text("보관하기")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SantagoSecondaryButtonStyle())
                    .disabled(isSaving)

                    Button {
                        createAlbum()
                    } label: {
                        if isSaving {
                            ProgressView()
                                .tint(.white)
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("앨범 만들기")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(SantagoPrimaryButtonStyle())
                    .disabled(isSaving || selectedPhotoIDs.isEmpty)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 14)
                .background(.ultraThinMaterial)
            }
        }
        .alert("처리하지 못했어요", isPresented: errorAlertBinding) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "잠시 후 다시 시도해 주세요.")
        }
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    errorMessage = nil
                }
            }
        )
    }

    private func archiveCandidate() {
        do {
            try model.archivePendingHikeCandidate(item)
            dismiss()
        } catch {
            errorMessage = "후보를 보관한 앨범에 넣지 못했어요."
        }
    }

    private func createAlbum() {
        guard !isSaving else {
            return
        }

        isSaving = true
        Task {
            defer {
                isSaving = false
            }

            do {
                try await model.acceptPendingHikeCandidate(item, selectedPhotoIDs: selectedPhotoIDs)
                dismiss()
            } catch {
                errorMessage = "후보 앨범을 만들지 못했어요."
            }
        }
    }
}

private struct HikeCandidateDecisionHeader: View {
    let item: HikeCandidateExperimentItem

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.record.mountain.albumDisplayName)
                        .font(.system(.title3, design: .rounded, weight: .heavy))
                        .foregroundStyle(SantagoTheme.ink)

                    Text("앨범에 넣을 사진을 확인해요")
                        .font(.subheadline)
                        .foregroundStyle(SantagoTheme.mutedText)
                }

                Spacer()

                Text("\(item.score)")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(SantagoTheme.deepGreen)
                    .clipShape(Capsule())
            }

            HStack(spacing: 8) {
                HikeCandidateSignalChip(title: "\(item.record.photoCount)장", icon: "photo.on.rectangle")
                HikeCandidateSignalChip(title: item.durationText, icon: "clock")
                HikeCandidateSignalChip(title: item.movementText, icon: "figure.hiking")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .santagoCard(cornerRadius: 28, shadowOpacity: 0.68)
    }
}

private struct HikeCandidateReasonCard: View {
    let item: HikeCandidateExperimentItem

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("왜 후보인가요?")
                .font(.headline.weight(.heavy))
                .foregroundStyle(SantagoTheme.ink)

            VStack(alignment: .leading, spacing: 9) {
                ForEach(item.reasons.prefix(4), id: \.self) { reason in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(SantagoTheme.sage)
                            .padding(.top, 1)

                        Text(reason)
                            .font(.subheadline)
                            .foregroundStyle(SantagoTheme.mutedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .santagoCard(cornerRadius: 24, shadowOpacity: 0.58)
    }
}

private struct HikeCandidatePhotoSelectionGrid: View {
    let model: HikeLibraryModel
    let photos: [PhotoMetadata]
    @Binding var selectedPhotoIDs: Set<String>
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("사진 선택")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(SantagoTheme.ink)

                Spacer()

                Text("\(selectedPhotoIDs.count)/\(photos.count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(SantagoTheme.mist.opacity(0.9))
                    .clipShape(Capsule())
            }

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(photos) { photo in
                    Button {
                        toggle(photo.id)
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            PhotoThumbnailView(
                                model: model,
                                localIdentifier: photo.id,
                                targetSize: CGSize(width: 180, height: 180)
                            )
                            .aspectRatio(1, contentMode: .fill)
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(
                                        selectedPhotoIDs.contains(photo.id) ? SantagoTheme.deepGreen : .white.opacity(0.35),
                                        lineWidth: selectedPhotoIDs.contains(photo.id) ? 3 : 1
                                    )
                            }

                            Image(systemName: selectedPhotoIDs.contains(photo.id) ? "checkmark.circle.fill" : "circle")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(selectedPhotoIDs.contains(photo.id) ? SantagoTheme.deepGreen : .white.opacity(0.92))
                                .padding(7)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .santagoCard(cornerRadius: 24, shadowOpacity: 0.58)
    }

    private func toggle(_ id: String) {
        if selectedPhotoIDs.contains(id) {
            selectedPhotoIDs.remove(id)
        } else {
            selectedPhotoIDs.insert(id)
        }
    }
}

private struct HikeCandidateSignalChip: View {
    let title: String
    let icon: String

    var body: some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.bold))
            .foregroundStyle(SantagoTheme.deepGreen)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(SantagoTheme.mist.opacity(0.9))
            .clipShape(Capsule())
            .lineLimit(1)
    }
}

private struct HikeCandidateInboxEmptyState: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
                .frame(width: 40, height: 40)
                .background(SantagoTheme.mist.opacity(0.82))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text("확인할 후보가 없어요")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)

                Text("보관한 후보는 보관한 앨범에서 다시 볼 수 있어요.")
                    .font(.caption)
                    .foregroundStyle(SantagoTheme.mutedText)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.58))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
