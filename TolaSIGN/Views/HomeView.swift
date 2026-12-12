import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct HomeView: View {
    @EnvironmentObject private var library: AppLibrary
    @EnvironmentObject private var certificates: CertificateStore
    @EnvironmentObject private var router: AppRouter

    @State private var showIPAImporter = false
    @State private var activeSheet: HomeSheet?
    @State private var isImporting = false
    @State private var importError: String?
    @State private var showImportError = false

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    identitySection
                    signCard
                    quickActions
                    recentSection
                    howItWorks
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 34)
            }
            .overlay(alignment: .top) {
                if isImporting {
                    importingBanner
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .sign(let app):
                SignFlowView(app: app)
                    .environmentObject(library)
                    .environmentObject(certificates)
                    .environmentObject(router)
            case .certificate:
                CertificateImportView()
                    .environmentObject(certificates)
            case .picker:
                AppPickerView()
                    .environmentObject(library)
                    .environmentObject(certificates)
                    .environmentObject(router)
            case .signed(let app):
                SignedAppDetailView(app: app)
                    .environmentObject(library)
            }
        }
        .onChange(of: router.appToSign) { app in
            guard let app else { return }
            router.appToSign = nil
            activeSheet = .sign(app)
        }
        .onChange(of: router.showCertificateImport) { shouldShow in
            guard shouldShow else { return }
            router.showCertificateImport = false
            activeSheet = .certificate
        }
        .onAppear {
            if let app = router.appToSign {
                router.appToSign = nil
                activeSheet = .sign(app)
            } else if router.showCertificateImport {
                router.showCertificateImport = false
                activeSheet = .certificate
            }
        }
        .fileImporter(
            isPresented: $showIPAImporter,
            allowedContentTypes: [.item],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .alert("Could not import IPA", isPresented: $showImportError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "Unknown error")
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 13) {
            LogoMark(size: 46)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("TolaSIGN")
                        .font(.system(size: 29, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Pill(text: "LOCAL", icon: "lock.fill")
                }

                Text("Sign IPAs on-device. Keep your keys close.")
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 6)
    }

    @ViewBuilder
    private var identitySection: some View {
        if let certificate = certificates.preferredCertificate {
            certificateCard(certificate)
        } else {
            addCertificateCard
        }
    }

    private func certificateCard(_ certificate: SigningCertificate) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Theme.accent.opacity(0.12))
                                .frame(width: 40, height: 40)
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            Text(certificate.displayName)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text(certificate.profileName)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 8)

                        StatusPill(
                            text: certificate.validity.label,
                            color: validityColor(certificate)
                        )
                    }

                    Hairline()

                    HStack(spacing: 16) {
                        MetricView(label: "TEAM", value: certificate.teamID)
                        MetricView(label: "APP ID", value: certificate.isWildcard ? "Wildcard" : "Explicit")
                        MetricView(label: "EXPIRES", value: certificate.daysRemainingText)
                    }

                    Button {
                        Haptics.tap()
                        router.selectedTab = 2
                    } label: {
                        HStack {
                            Text("Manage certificates")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var addCertificateCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 15) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Theme.accent.opacity(0.10))
                            .frame(width: 42, height: 42)
                        Image(systemName: "person.badge.key.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Add a signing identity")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                        Text("Import the .p12 and .mobileprovision from your Apple Developer account.")
                            .font(.system(size: 12, weight: .regular, design: .rounded))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Button {
                    Haptics.tap()
                    activeSheet = .certificate
                } label: {
                    Label("Import certificate", systemImage: "plus")
                }
                .buttonStyle(PrimaryButtonStyle())

                HStack(spacing: 7) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Stored on this iPhone only. The password goes into Keychain.")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                }
                .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var signCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 15) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "signature")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Theme.accent.opacity(0.10)))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(certificates.certificates.isEmpty ? "Start with a certificate" : "Ready to sign")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                        Text("Choose an IPA, match it to your profile, and let zsign re-sign the bundle.")
                            .font(.system(size: 12, weight: .regular, design: .rounded))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Button {
                    beginSigning()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "signature")
                        Text("Sign an IPA")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())

                HStack(spacing: 10) {
                    Button {
                        Haptics.tap()
                        showIPAImporter = true
                    } label: {
                        Label("Import IPA", systemImage: "plus")
                    }
                    .buttonStyle(SecondaryButtonStyle())

                    Button {
                        Haptics.tap()
                        activeSheet = .certificate
                    } label: {
                        Label("Certificate", systemImage: "checkmark.seal")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }

                HStack(spacing: 7) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .bold))
                    Text("Everything runs locally. Nothing is uploaded.")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                }
                .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var quickActions: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            QuickActionCard(
                icon: "square.and.arrow.down",
                title: "Import IPA",
                detail: "\(library.imported.count) in library",
                tint: Theme.info
            ) {
                Haptics.tap()
                showIPAImporter = true
            }

            QuickActionCard(
                icon: "checkmark.seal",
                title: "Certificates",
                detail: "\(certificates.certificates.count) saved",
                tint: Theme.accent
            ) {
                Haptics.tap()
                router.selectedTab = 2
            }

            QuickActionCard(
                icon: "square.stack.3d.up",
                title: "Signed apps",
                detail: "\(library.signed.count) ready",
                tint: Theme.warning
            ) {
                Haptics.tap()
                router.selectedTab = 1
            }

            QuickActionCard(
                icon: "gearshape",
                title: "Settings",
                detail: "Storage & about",
                tint: Theme.textSecondary
            ) {
                Haptics.tap()
                router.selectedTab = 3
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if library.signed.isEmpty {
                SectionTitle(
                    title: "Recent signatures",
                    subtitle: "Your signed IPAs will appear here."
                )
            } else {
                SectionTitle(
                    title: "Recent signatures",
                    subtitle: "Tap one to share or inspect it.",
                    actionTitle: "Library",
                    action: { router.selectedTab = 1 }
                )
            }

            if library.signed.isEmpty {
                GlassCard {
                    HStack(spacing: 12) {
                        Image(systemName: "tray")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.textTertiary)
                        Text("Nothing signed yet. Import an IPA to get started.")
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.textSecondary)
                        Spacer(minLength: 0)
                    }
                }
            } else {
                ForEach(Array(library.signed.prefix(3))) { app in
                    Button {
                        Haptics.tap()
                        activeSheet = .signed(app)
                    } label: {
                        RecentSignedRow(app: app)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "How it works")

            GlassCard {
                VStack(alignment: .leading, spacing: 16) {
                    StepRow(
                        number: 1,
                        title: "Add your identity",
                        detail: "Import a .p12 and the .mobileprovision generated for it."
                    )
                    Hairline()
                    StepRow(
                        number: 2,
                        title: "Pick an IPA",
                        detail: "TolaSIGN reads its bundle ID, version, and icon without uploading it."
                    )
                    Hairline()
                    StepRow(
                        number: 3,
                        title: "Sign & install",
                        detail: "Export the signed IPA, then hand it to SideStore, AltStore, or Sideloadly."
                    )
                }
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 7) {
            Text("TolaSIGN \(AppInfo.version) · zsign engine")
            Text("Only sign apps you own or have permission to modify.")
        }
        .font(.system(size: 10, weight: .medium, design: .rounded))
        .foregroundStyle(Theme.textTertiary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private var importingBanner: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(Theme.accent)
            Text("Importing IPA…")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(Theme.backgroundLift)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.3), radius: 18, y: 8)
    }

    private func beginSigning() {
        Haptics.tap()

        guard !certificates.certificates.isEmpty else {
            activeSheet = .certificate
            return
        }

        guard !library.imported.isEmpty else {
            showIPAImporter = true
            return
        }

        if library.imported.count == 1, let app = library.imported.first {
            activeSheet = .sign(app)
        } else {
            activeSheet = .picker
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            guard url.pathExtension.lowercased() == "ipa" else {
                importError = "Choose a .ipa file, not a .\(url.pathExtension) file."
                showImportError = true
                return
            }
            isImporting = true
            Task {
                do {
                    let app = try await library.importIPA(from: url)
                    isImporting = false
                    activeSheet = .sign(app)
                    Haptics.success()
                } catch {
                    isImporting = false
                    importError = error.localizedDescription
                    showImportError = true
                    Haptics.error()
                }
            }
        case .failure(let error):
            if (error as NSError).code == NSUserCancelledError {
                return
            }
            importError = error.localizedDescription
            showImportError = true
        }
    }

    private func validityColor(_ certificate: SigningCertificate) -> Color {
        switch certificate.validity {
        case .valid: return Theme.accent
        case .expiringSoon: return Theme.warning
        case .expired: return Theme.danger
        }
    }
}

private enum HomeSheet: Identifiable {
    case sign(ImportedApp)
    case certificate
    case picker
    case signed(SignedApp)

    var id: String {
        switch self {
        case .sign(let app): return "sign-\(app.id)"
        case .certificate: return "certificate"
        case .picker: return "picker"
        case .signed(let app): return "signed-\(app.id)"
        }
    }
}

private struct QuickActionCard: View {
    let icon: String
    let title: String
    let detail: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(tint.opacity(0.11)))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text(detail)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
        .buttonStyle(.plain)
    }
}

private struct MetricView: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct RecentSignedRow: View {
    let app: SignedApp

    var body: some View {
        HStack(spacing: 12) {
            AppIconView(url: app.iconURL, name: app.displayName, size: 46)

            VStack(alignment: .leading, spacing: 3) {
                Text(app.displayName)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text("\(app.versionDisplay) · \(app.certificateName)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(app.size.formattedBytes)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                Text(app.signedAt.shortDay)
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textTertiary)
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.textTertiary)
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
