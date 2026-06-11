import SwiftUI

struct LaunchLoadingView: View {
    var body: some View {
        VStack(spacing: 18) {
            BrandMarkView(size: 104)

            VStack(spacing: 8) {
                ProgressView()
                    .controlSize(.large)
                    .tint(SantagoTheme.deepGreen)

                Text("산행 앨범을 불러오는 중이에요")
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.deepGreen)
            }
        }
        .padding(28)
        .frame(maxWidth: 320)
        .santagoCard(cornerRadius: 30)
        .padding(24)
    }
}

#Preview("Launch Loading") {
    SantagoPreviewFixtures.canvas {
        LaunchLoadingView()
    }
}
