import SwiftUI

struct LogoMark: View {
    var size: CGFloat = 42

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Theme.accent, Theme.accentSoft],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Text("T")
                .font(.system(size: size * 0.62, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 0.02, green: 0.09, blue: 0.07))
                .offset(y: -size * 0.02)

            Circle()
                .fill(Color.white.opacity(0.92))
                .frame(width: size * 0.09, height: size * 0.09)
                .offset(x: size * 0.27, y: -size * 0.27)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
        )
        .shadow(color: Theme.accent.opacity(0.22), radius: size * 0.24, y: size * 0.10)
    }
}
