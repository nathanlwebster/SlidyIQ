import SwiftUI

/// Deep night gradient with slow-drifting blurred color blobs behind the game.
struct BackgroundView: View {
    @State private var drift = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                LinearGradient(colors: [Theme.backgroundTop, Theme.backgroundBottom],
                               startPoint: .top, endPoint: .bottom)
                blob(Theme.tileColors[5], size: w * 1.1)
                    .offset(x: drift ? -w * 0.30 : -w * 0.10, y: drift ? -h * 0.30 : -h * 0.22)
                blob(Theme.tileColors[4], size: w * 0.9)
                    .offset(x: drift ? w * 0.35 : w * 0.20, y: drift ? h * 0.05 : h * 0.15)
                blob(Theme.tileColors[6], size: w * 0.8)
                    .offset(x: drift ? -w * 0.15 : w * 0.05, y: drift ? h * 0.38 : h * 0.30)
            }
            .frame(width: w, height: h)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }

    private func blob(_ color: Color, size: CGFloat) -> some View {
        Circle()
            .fill(color.opacity(0.22))
            .frame(width: size, height: size)
            .blur(radius: size * 0.28)
    }
}
