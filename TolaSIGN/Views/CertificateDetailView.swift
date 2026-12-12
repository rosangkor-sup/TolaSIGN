import SwiftUI

struct CertificateDetailView: View {
    let certificate: SigningCertificate

    @EnvironmentObject private var certificates: CertificateStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss

    @State private var showDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header

                        if certificate.validity == .expired {
                            notice(
                                icon: "exclamationmark.triangle.fill",
                                text: "This profile is expired. Apps signed with it will not install until you import a renewed profile.",
                                color: Theme.danger
                            )
                        } else if certificate.validity == .expiringSoon {
                            notice(
                                icon: "clock.badge.exclamationmark.fill",
                                text: "This profile expires soon. Re-sign and reinstall before it expires.",
                                color: Theme.warning
                            )
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                sectionTitle("Identity")
                                InfoRow(label: "Certificate", value: certificate.certificateCommonName)
                                Hairline()
                                InfoRow(label: "Team ID", value: certificate.teamID, monospaced: true)
                                Hairline()
                                InfoRow(label: "Profile", value: certificate.profileName)
                                Hairline()
                                InfoRow(label: "App ID", value: certificate.bundleIdentifier, monospaced: true)
                                Hairline()
                                InfoRow(label: "Type", value: certificate.installType)
                            }
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                sectionTitle("Validity")
                                InfoRow(label: "Profile expires", value: certificate.profileExpiration.shortDay)
                                Hairline()
                                InfoRow(
                                    label: "Remaining",
                                    value: certificate.daysRemainingText,
                                    valueColor: validityColor
                                )
                                Hairline()
                                InfoRow(label: "Imported", value: certificate.createdAt.shortDay)
                            }
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                sectionTitle("Install rules")
                                InfoRow(
                                    label: "App ID scope",
                                    value: certificate.isWildcard ? "Wildcard" : "Explicit",
                                    monospaced: certificate.isWildcard
                                )
                                Hairline()
                                InfoRow(
                                    label: "Devices",
                                    value: certificate.provisionsAllDevices
                                        ? "All devices (enterprise)"
                                        : (certificate.deviceCount == 0 ? "No device list" : "\(certificate.deviceCount) registered")
                                )
                                Hairline()
                                InfoRow(
                                    label: "Debugging",
                                    value: certificate.getTaskAllow ? "get-task-allow enabled" : "Release-style profile"
                                )
                            }
                        }

                        Button {
                            Haptics.tap()
                            router.selectedTab = 0
                            dismiss()
                        } label: {
                            Label("Use for signing", systemImage: "signature")
                        }
                        .buttonStyle(PrimaryButtonStyle())

                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Label("Delete certificate", systemImage: "trash")
                        }
                        .buttonStyle(SecondaryButtonStyle(destructive: true))

                        Text("Deleting a certificate removes its .p12, profile, and Keychain password from this iPhone. Signed IPAs are not deleted.")
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.bottom, 8)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Certificate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .alert("Delete certificate?", isPresented: $showDeleteConfirmation) {
                Button("Delete", role: .destructive) {
                    Haptics.warning()
                    certificates.delete(certificate)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The private key, profile, and password will be removed from TolaSIGN.")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 13) {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.10))
                        .frame(width: 52, height: 52)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(certificate.displayName)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text(certificate.certificateCommonName)
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                StatusPill(text: certificate.validity.label, color: validityColor)
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .tracking(1.2)
            .foregroundStyle(Theme.textTertiary)
    }

    private func notice(icon: String, text: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color)
            Text(text)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(color.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(color.opacity(0.18), lineWidth: 1)
        )
    }

    private var validityColor: Color {
        switch certificate.validity {
        case .valid: return Theme.accent
        case .expiringSoon: return Theme.warning
        case .expired: return Theme.danger
        }
    }
}
