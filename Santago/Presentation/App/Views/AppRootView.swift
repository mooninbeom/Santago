import SwiftUI

struct AppRootView: View {
    let model: HikeLibraryModel
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("SantagoDidCompletePermissionOnboarding") private var didCompletePermissionOnboarding = false
//    @State private var isShowingSplash = true
    @State private var didStartBootstrap = false
    @State private var isProgressExpanded = false
    @State private var shouldExpandPermissionProgress = false

    var body: some View {
        ZStack {
            SantagoTheme.backgroundGradient
                .ignoresSafeArea()

            visibleContent
//                .opacity(isShowingSplash ? 0 : 1)
//                .allowsHitTesting(!isShowingSplash)

//            if isShowingSplash {
//                SplashView()
//                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
//            }
        }
        .task {
            await startApp()
        }
        .onChange(of: model.isUpdatingAlbum) { _, isUpdating in
            if !isUpdating {
                isProgressExpanded = false
            }
        }
        .onChange(of: model.analysisState) { _, state in
            switch state {
            case .analyzing where shouldExpandPermissionProgress:
                isProgressExpanded = true
                shouldExpandPermissionProgress = false
            case .ready, .empty, .failed:
                shouldExpandPermissionProgress = false
            default:
                break
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, didStartBootstrap else {
                return
            }

            model.refreshPhotoAuthorizationStatus()
        }
    }

    @ViewBuilder
    private var visibleContent: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-SantagoShowPermissionScreen") {
            PermissionView(model: model, onPermissionFlowCompleted: completePermissionOnboarding)
        } else {
            content
        }
        #else
        content
        #endif
    }

    @ViewBuilder
    private var content: some View {
        switch model.analysisState {
        case .idle:
            SantagoMainTabView(model: model)
        case .needsPermission:
            PermissionView(model: model, onPermissionFlowCompleted: completePermissionOnboarding)
        case .analyzing(let message):
            if isProgressExpanded {
                AnalyzingView(
                    message: message,
                    imageLoadProgress: model.imageLoadProgress,
                    canContinueInAlbum: true
                ) {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                        isProgressExpanded = false
                    }
                }
            } else {
                SantagoMainTabView(
                    model: model,
                    showsProgressOverlay: true,
                    progressOverlayMessage: message
                ) {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                        isProgressExpanded = true
                    }
                }
            }
        case .ready:
            SantagoMainTabView(model: model)
        case .empty:
            SantagoMainTabView(model: model)
        case .failed(let message):
            AnalysisErrorView(model: model, message: message)
        }
    }

    private func startApp() async {
        guard !didStartBootstrap else {
            return
        }

        didStartBootstrap = true

        async let bootstrap: Void = model.bootstrap(
            shouldAutoUpdateAlbum: didCompletePermissionOnboarding
        )
//        try? await Task.sleep(for: .milliseconds(1_100))

//        withAnimation(.easeOut(duration: 0.28)) {
//            isShowingSplash = false
//        }

        await bootstrap
    }

    private func completePermissionOnboarding() {
        didCompletePermissionOnboarding = true
        shouldExpandPermissionProgress = true
    }
}

private enum SantagoAppTab: Hashable {
    case album
    // case mountainInfo
    // case challenge
    case my
}

struct SantagoMainTabView: View {
    let model: HikeLibraryModel
    var showsProgressOverlay = false
    var progressOverlayMessage: String?
    var onProgressOverlayTap: (() -> Void)?
    @State private var selectedTab: SantagoAppTab = .album

    var body: some View {
        TabView(selection: $selectedTab) {
            HikeRecordsView(model: model)
                .tag(SantagoAppTab.album)
                .tabItem {
                    Label("앨범", systemImage: "photo.on.rectangle.angled")
                }

//            MountainInfoView(model: model)
//                .tag(SantagoAppTab.mountainInfo)
//                .tabItem {
//                    Label("산 정보", systemImage: "mountain.2.fill")
//                }
//
//            ChallengeCenterView(model: model)
//                .tag(SantagoAppTab.challenge)
//                .tabItem {
//                    Label("도전", systemImage: "flag.checkered")
//                }

            MyPageView(model: model)
                .tag(SantagoAppTab.my)
                .tabItem {
                    Label("내 정보", systemImage: "person.crop.circle")
                }
        }
        .tint(SantagoTheme.deepGreen)
        .overlay(alignment: .bottom) {
            if showsProgressOverlay, model.isUpdatingAlbum {
                AlbumPreparationOverlay(
                    message: model.albumUpdateMessage ?? progressOverlayMessage ?? "앨범을 준비하는 중이에요",
                    progress: model.imageLoadProgress,
                    onTap: onProgressOverlayTap
                )
                .padding(.horizontal, 18)
                .padding(.bottom, 76)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

private struct AlbumPreparationOverlay: View {
    let message: String
    let progress: AnalysisProgressCount?
    var onTap: (() -> Void)?

    var body: some View {
        Button {
            onTap?()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(SantagoTheme.mist)
                        .frame(width: 42, height: 42)

                    Image(systemName: "icloud.and.arrow.down")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Text("산행 앨범 준비 중")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(SantagoTheme.ink)
                            .lineLimit(1)

                        if let progress {
                            Text(progress.displayText)
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(SantagoTheme.deepGreen)
                                .monospacedDigit()
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(SantagoTheme.meadow.opacity(0.42))
                                .clipShape(Capsule())
                        }
                    }

                    Text(message)
                        .font(.caption)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .lineLimit(1)

                    MiniPreparationProgressBar(fraction: progress?.fraction ?? 0)
                }

                Image(systemName: "chevron.up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.sage)
                    .padding(.leading, 2)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.62), lineWidth: 1)
            }
            .shadow(color: SantagoTheme.albumShadow.opacity(1.15), radius: 18, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("앨범 미리보기 준비 진행률")
        .accessibilityHint("탭하면 진행 화면으로 돌아가요")
    }
}

private struct MiniPreparationProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            let clamped = min(max(fraction, 0), 1)
            let width = max(8, proxy.size.width * clamped)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(SantagoTheme.mist.opacity(0.9))

                Capsule()
                    .fill(SantagoTheme.sage)
                    .frame(width: width)
            }
        }
        .frame(height: 6)
    }
}

#Preview {
    AppRootView(model: .preview(state: .ready))
}

#Preview("Main Tabs") {
    SantagoMainTabView(model: SantagoPreviewFixtures.model())
}

#Preview("Main Tabs Updating Overlay") {
    SantagoMainTabView(
        model: SantagoPreviewFixtures.updatingModel(),
        showsProgressOverlay: true
    )
}

#Preview("Root Needs Permission") {
    AppRootView(model: SantagoPreviewFixtures.model(state: .needsPermission))
}

#Preview("Root Analyzing") {
    AppRootView(model: SantagoPreviewFixtures.model(state: .analyzing("사진 속 날짜와 위치를 읽는 중이에요")))
}
