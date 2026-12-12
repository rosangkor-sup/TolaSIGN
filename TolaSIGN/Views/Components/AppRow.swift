import SwiftUI

struct AppRow: View {
    let iconURL: URL?
    let title: String
    let subtitle: String
    var sizeText: String? = nil
    var dateText: String? = nil
    var showChevron: Bool = true

    var body: some View {
        HStack(spacing: 12) {
            AppIconView(url: iconURL, name: title, size: 48)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if sizeText != nil || dateText != nil {
                VStack(alignment: .trailing, spacing: 4) {
                    if let sizeText {
                        Text(sizeText)
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    if let dateText {
                        Text(dateText)
                            .font(.system(size: 9.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
            }

            if showChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
    }
}
