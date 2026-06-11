import SwiftUI

struct PermissionView: View {
    let model: HikeLibraryModel
    var onPermissionFlowCompleted: () -> Void = {}
    @State private var selectedPage: PermissionOnboardingPage = .autoAlbum
    @State private var isRequestingPermission = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                TabView(selection: $selectedPage) {
                    ForEach(PermissionOnboardingPage.allCases) { page in
                        PermissionOnboardingPageView(page: page)
                            .tag(page)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .ignoresSafeArea(.container, edges: [.top, .bottom])

                PermissionOnboardingFooter(
                    selectedPage: $selectedPage,
                    isRequestingPermission: isRequestingPermission,
                    usesDarkOverlay: selectedPage.usesScreenshotBackground,
                    bottomInset: proxy.safeAreaInsets.bottom,
                    onRequestPermission: {
                        guard !isRequestingPermission else {
                            return
                        }

                        isRequestingPermission = true
                        Task {
                            onPermissionFlowCompleted()
                            await model.requestPermissionAndUpdateAlbum()

                            if !model.authorizationStatus.allowsRead {
                                isRequestingPermission = false
                            }
                        }
                    }
                )
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
    }
}

private enum PermissionOnboardingPage: Int, CaseIterable, Identifiable {
    case autoAlbum
    case mapCollection
    case permission

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .autoAlbum:
            return "사진첩 속 산행이\n자동으로 앨범이 돼요"
        case .mapCollection:
            return "다녀온 산을\n지도와 컬렉션으로 봐요"
        case .permission:
            return "사진 위치 정보로\n산행 앨범을 만들어요"
        }
    }

    var subtitle: String {
        switch self {
        case .autoAlbum:
            return "촬영 날짜와 위치를 기준으로 같은 산행의 사진을 묶고, 산 이름이 담긴 앨범으로 정리해요."
        case .mapCollection:
            return "앨범이 쌓이면 지도에서 다녀온 산을 확인하고, 같은 산의 기록을 컬렉션으로 다시 볼 수 있어요."
        case .permission:
            return "산타고가 사진첩을 정리하려면 사진의 촬영 날짜와 위치 정보를 읽을 수 있어야 해요."
        }
    }

    var screenshotAssetName: String? {
        switch self {
        case .autoAlbum:
            return "OnboardingAutoAlbum"
        case .mapCollection:
            return "OnboardingMapCollection"
        case .permission:
            return nil
        }
    }

    var usesScreenshotBackground: Bool {
        screenshotAssetName != nil
    }

    var isLast: Bool {
        self == Self.allCases.last
    }

    var next: PermissionOnboardingPage {
        Self.allCases[min(rawValue + 1, Self.allCases.count - 1)]
    }
}

private struct PermissionOnboardingPageView: View {
    let page: PermissionOnboardingPage

    var body: some View {
        if let assetName = page.screenshotAssetName {
            OnboardingScreenshotBackgroundPage(page: page, assetName: assetName)
        } else {
            PermissionExplanationPage(page: page)
        }
    }
}

private struct OnboardingScreenshotBackgroundPage: View {
    let page: PermissionOnboardingPage
    let assetName: String

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                Image(assetName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                    .ignoresSafeArea(.container, edges: [.top, .bottom])

                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.00),
                        .init(color: .black.opacity(0.4), location: 0.32),
                        .init(color: .black.opacity(0.7), location: 0.68),
                        .init(color: .black.opacity(1), location: 1.00)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: min(proxy.size.height * 0.70, 610))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(.container, edges: [.top, .bottom])

                VStack(alignment: .leading, spacing: 10) {
                    Text(page.title)
                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .minimumScaleFactor(0.76)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(page.subtitle)
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.82))
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .shadow(color: .black.opacity(0.28), radius: 10, y: 3)
                .padding(.horizontal, 24)
                .padding(.bottom, max(178, proxy.safeAreaInsets.bottom + 150))
                .frame(maxWidth: 430, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .ignoresSafeArea(.container, edges: [.top, .bottom])
    }
}

private struct PermissionExplanationPage: View {
    let page: PermissionOnboardingPage

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(page.title)
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(SantagoTheme.ink)
                        .lineLimit(3)
                        .minimumScaleFactor(0.76)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(page.subtitle)
                        .font(.body)
                        .foregroundStyle(SantagoTheme.mutedText)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if page == .permission {
                    PermissionTrustCard()
                }
            }
            .padding(20)
            .padding(.top, 96)
            .padding(.bottom, 156)
            .frame(maxWidth: 430)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background {
            ZStack {
                SantagoTheme.backgroundGradient

                LinearGradient(
                    colors: [
                        .clear,
                        SantagoTheme.appIconBackground.opacity(0.52),
                        SantagoTheme.cream.opacity(0.72)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea()
        }
    }
}

private struct PermissionTrustCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PermissionTrustPoint(icon: "calendar.badge.clock", title: "촬영 날짜와 위치만 확인", text: "산행 앨범을 만들기 위한 메타데이터를 읽어요.")
            PermissionTrustPoint(icon: "iphone", title: "기기 안에서 정리", text: "사진 원본을 서버로 보내지 않고 기기 안에서 분석해요.")
            PermissionTrustPoint(icon: "checkmark.circle.fill", title: "원할 때 다시 관리", text: "iOS 설정에서 사진 접근 권한을 언제든 변경할 수 있어요.")
        }
        .padding(18)
        .santagoCard(cornerRadius: 26, shadowOpacity: 0.64)
    }
}

private struct PermissionTrustPoint: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.headline.weight(.bold))
                .foregroundStyle(SantagoTheme.deepGreen)
                .frame(width: 34, height: 34)
                .background(SantagoTheme.mist.opacity(0.86))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)

                Text(text)
                    .font(.footnote)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct PermissionOnboardingFooter: View {
    @Binding var selectedPage: PermissionOnboardingPage
    let isRequestingPermission: Bool
    let usesDarkOverlay: Bool
    let bottomInset: CGFloat
    let onRequestPermission: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 7) {
                ForEach(PermissionOnboardingPage.allCases) { page in
                    Capsule()
                        .fill(dotColor(for: page))
                        .frame(width: page == selectedPage ? 22 : 7, height: 7)
                        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: selectedPage)
                }
            }

            if isRequestingPermission {
                PermissionPreparationStatusCard()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            Button {
                guard !isRequestingPermission else {
                    return
                }

                if selectedPage.isLast {
                    onRequestPermission()
                } else {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                        selectedPage = selectedPage.next
                    }
                }
            } label: {
                if isRequestingPermission {
                    HStack(spacing: 9) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)

                        Text("사진첩을 준비하는 중이에요")
                    }
                } else {
                    Label(
                        selectedPage.isLast ? "사진 접근 허용하고 시작하기" : "다음",
                        systemImage: selectedPage.isLast ? "photo.on.rectangle.angled" : "arrow.right"
                    )
                }
            }
            .buttonStyle(SantagoPrimaryButtonStyle())
            .disabled(isRequestingPermission)
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 24 + bottomInset)
        .frame(maxWidth: .infinity)
        .background {
            if usesDarkOverlay {
                Color.clear
            } else {
                ZStack {
                    LinearGradient(
                        colors: [
                            .clear,
                            SantagoTheme.appIconBackground.opacity(0.88),
                            SantagoTheme.cream.opacity(0.92)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .opacity(0.66)
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
    }

    private func dotColor(for page: PermissionOnboardingPage) -> Color {
        if page == selectedPage {
            return usesDarkOverlay ? .white : SantagoTheme.deepGreen
        }

        return usesDarkOverlay ? .white.opacity(0.28) : SantagoTheme.hairline.opacity(0.7)
    }
}

private struct PermissionPreparationStatusCard: View {
    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(SantagoTheme.mist.opacity(0.92))
                    .frame(width: 32, height: 32)

                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("권한을 확인하고 있어요")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)

                Text("잠시 후 산행 앨범 정리가 시작돼요")
                    .font(.caption2)
                    .foregroundStyle(SantagoTheme.mutedText)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: 430, alignment: .leading)
        .background(SantagoTheme.softWhite.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        }
    }
}

#Preview("Permission View") {
    SantagoPreviewFixtures.canvas {
        PermissionView(model: SantagoPreviewFixtures.model(state: .needsPermission))
    }
}

#Preview("Permission Components") {
    PermissionOnboardingPageView(page: .autoAlbum)
}
