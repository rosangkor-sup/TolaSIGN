import Foundation
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var library: AppLibrary
    @EnvironmentObject private var signing: SigningService

    @State private var importedBytes: Int64 = 0
    @State private var signedBytes: Int64 = 0
    @State private var certificateBytes: Int64 = 0
    @State private var showClearConfirmation = false

    private var totalBytes: Int64 {
        importedBytes + signedBytes + certificateBytes
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        storageCard
                        privacyCard
                        aboutCard
                        creditsCard
                        disclaimerCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 32)
                }
            }
            .navigationBarHidden(true)
            .onAppear(perform: refreshStorage)
            .alert("Clear temporary files?", isPresented: $showClearConfirmation) {
                Button("Clear", role: .destructive) {
                    guard !signing.isSigning else { return }
                    library.clearTemporaryFiles()
                    refreshStorage()
                    Haptics.success()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Only work files from unfinished signing jobs are removed. Your IPAs, signed apps, and certificates stay.")
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Settings")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
            Text("Storage, privacy, and the fine print.")
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
    }

    private var storageCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("Storage")

                InfoRow(label: "Imported IPAs", value: importedBytes.formattedBytes)
                Hairline()
                InfoRow(label: "Signed IPAs", value: signedBytes.formattedBytes)
                Hairline()
                InfoRow(label: "Certificates", value: certificateBytes.formattedBytes)
                Hairline()
                InfoRow(label: "Total", value: totalBytes.formattedBytes, valueColor: Theme.accent)

                Button {
                    showClearConfirmation = true
                } label: {
                    Label("Clear temporary files", systemImage: "trash.slash")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(signing.isSigning)
                .padding(.top, 4)

                Text("Signed and imported files are visible in Files → On My iPhone → TolaSIGN.")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var privacyCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 13) {
                sectionTitle("Privacy")

                privacyRow(
                    icon: "iphone",
                    title: "On-device only",
                    detail: "Signing runs inside the app. IPAs, certificates, and passwords are not uploaded."
                )
                privacyRow(
                    icon: "key.fill",
                    title: "Keychain for secrets",
                    detail: "The .p12 password is stored in Keychain, not in a plist or the library index."
                )
                privacyRow(
                    icon: "lock.doc.fill",
                    title: "File protection",
                    detail: "Certificates use iOS file protection and stay inside the app container."
                )
            }
        }
    }

    private var aboutCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("About")

                HStack(spacing: 12) {
                    LogoMark(size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("TolaSIGN")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                        Text("Version \(AppInfo.version) (\(AppInfo.build))")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer()
                }

                Hairline()
                InfoRow(label: "Signing engine", value: "zsign (on-device)")
                Hairline()
                InfoRow(label: "Minimum iOS", value: "16.0")
                Hairline()
                InfoRow(label: "Network", value: "Not required")
            }
        }
    }

    private var creditsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                sectionTitle("Acknowledgements")

                credit(
                    title: "zsign",
                    detail: "Cross-platform iOS code signing by zhlynn.",
                    url: "https://github.com/zhlynn/zsign"
                )
                Hairline()
                credit(
                    title: "Zsign Swift package",
                    detail: "iOS packaging and Swift wrappers used by TolaSIGN.",
                    url: "https://github.com/khcrysalis/Zsign-Package"
                )
                Hairline()
                credit(
                    title: "ZIPFoundation",
                    detail: "IPA unpacking and repacking by Thomas Zoechling.",
                    url: "https://github.com/weichsel/ZIPFoundation"
                )
            }
        }
    }

    private var disclaimerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("Use responsibly")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
            }
            .foregroundStyle(Theme.warning)

            Text("TolaSIGN is a local signing utility. It does not provide certificates, bypass Apple's signing checks, or condone piracy. Only sign apps you own or have permission to modify, and follow the Apple Developer Program terms that apply to your certificate.")
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.warning.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.warning.opacity(0.14), lineWidth: 1)
        )
        .padding(.bottom, 8)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .tracking(1.2)
            .foregroundStyle(Theme.textTertiary)
    }

    private func privacyRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 24)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text(detail)
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private func credit(title: String, detail: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "link")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text(detail)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 3)
            }
        }
        .buttonStyle(.plain)
    }

    private func refreshStorage() {
        importedBytes = AppPaths.directorySize(AppPaths.imports)
        signedBytes = AppPaths.directorySize(AppPaths.signed)
        certificateBytes = AppPaths.directorySize(AppPaths.certificates)
    }
}
