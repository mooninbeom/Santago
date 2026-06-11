import SwiftUI

struct SplashView: View {
    var body: some View {
        ZStack {
            SantagoTheme.appIconBackground
                .ignoresSafeArea()

            VStack(spacing: 22) {
                Image("LaunchAppIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 132, height: 132)
                    .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))

                VStack(spacing: 8) {
                    Text("산타고")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(SantagoTheme.deepGreen)

                    Text("산행이 앨범처럼 쌓이는 순간")
                        .font(.headline)
                        .foregroundStyle(SantagoTheme.deepGreen.opacity(0.68))
                }
            }
            .padding(.horizontal, 32)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("산타고")
    }
}

#Preview {
    SplashView()
}
