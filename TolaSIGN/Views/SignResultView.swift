import SwiftUI

struct SignResultView: View {
    let signed: SignedApp

    @Environment(\.dismiss) private var dismiss
    @State private var activeSheet: SignResultSheet?

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        successHeader
                        fileCard

                        VStack(spacing: 10) {
                            Button {
                                Haptics.tap()
                                activeSheet = .share
                            } label: {
                                Label("Share / Save IPA", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(PrimaryButtonStyle())

                            Button {
                                Haptics.tap()
                                activeSheet = .install
                            } label: {
                                Label("How to install", systemImage: "arrow.down.app")
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }

                        installNote
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Signed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .share:
                    ActivityView(items: [signed.fileURL])
                case .install:
                    InstallGuideView(signed: signed)
                }
            }
        }
    }

    private var successHeader: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.10))
                    .frame(width: 84, height: 84)
                Circle()
                    .strokeBorder(Theme.accent.opacity(0.22), lineWidth: 1)
                    .frame(width: 84, height: 84)
                Image(systemName: "checkmark")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
            .shadow(color: Theme.accent.opacity(0.18), radius: 24)

            VStack(spacing: 5) {
                Text("Signed successfully")
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text("The profile is embedded and every Mach-O in the bundle was re-signed.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private var fileCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 13) {
                    AppIconView(url: signed.iconURL, name: signed.displayName, size: 54)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(signed.displayName)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Text(signed.bundleIdentifier)
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }

                Hairline()

                InfoRow(label: "Version", value: signed.versionDisplay)
                Hairline()
                InfoRow(label: "Certificate", value: signed.certificateName)
                Hairline()
                InfoRow(label: "File size", value: signed.size.formattedBytes)
                Hairline()
                InfoRow(label: "Signed", value: signed.signedAt.shortDateTime)

                HStack(spacing: 7) {
                    Image(systemName: "doc.fill")
                        .font(.system(size: 9, weight: .semibold))
                    Text(signed.fileName)
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .lineLimit(1)
                }
                .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var installNote: some View {
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.info)
                Text("iOS does not let a sandboxed app install another app. Share the IPA to SideStore or AltStore, or use Sideloadly on a computer.")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.info.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.info.opacity(0.15), lineWidth: 1)
            )

            Text("Saved in Files → On My iPhone → TolaSIGN → Signed")
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textTertiary)
        }
    }
}

private enum SignResultSheet: String, Identifiable {
    case share
    case install

    var id: String { rawValue }
}
