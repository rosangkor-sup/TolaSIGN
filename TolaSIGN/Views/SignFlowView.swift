import SwiftUI
import UIKit

struct SignFlowView: View {
    let app: ImportedApp

    @EnvironmentObject private var library: AppLibrary
    @EnvironmentObject private var certificates: CertificateStore
    @Environment(\.dismiss) private var dismiss

    @EnvironmentObject private var signing: SigningService
    @State private var selectedCertificateID: UUID?
    @State private var options = SigningOptions()
    @State private var showAdvanced = false
    @State private var activeSheet: SignFlowSheet?
    @State private var errorMessage: String?
    @State private var showError = false

    private var selectedCertificate: SigningCertificate? {
        if let selectedCertificateID,
           let certificate = certificates.certificates.first(where: { $0.id == selectedCertificateID }) {
            return certificate
        }
        return preferredCertificate
    }

    private var preferredCertificate: SigningCertificate? {
        certificates.certificates.first {
            $0.validity != .expired && $0.supports(bundleIdentifier: app.bundleIdentifier)
        } ?? certificates.preferredCertificate
    }

    private var effectiveBundleID: String {
        let custom = options.normalizedBundleIdentifier
        return custom.isEmpty ? app.bundleIdentifier : custom
    }

    private var profileSupportsApp: Bool {
        selectedCertificate?.supports(bundleIdentifier: effectiveBundleID) ?? false
    }

    private var canSign: Bool {
        !signing.isSigning
            && selectedCertificate != nil
            && selectedCertificate?.validity != .expired
            && profileSupportsApp
            && options.isCustomBundleIdentifierValid
            && options.isCustomVersionValid
    }

    private var warningMessage: String? {
        guard let certificate = selectedCertificate else { return nil }
        if certificate.validity == .expired {
            return "This provisioning profile has expired. Import a renewed profile before signing."
        }
        if !options.isCustomBundleIdentifierValid {
            return "The bundle identifier can only contain letters, numbers, dots, and hyphens, and cannot start or end with a dot or hyphen."
        }
        if !options.isCustomVersionValid {
            return "The version must look like 1, 1.2, or 1.2.3."
        }
        if !profileSupportsApp {
            return "This profile can sign \(certificate.bundleIdentifier), not \(effectiveBundleID). Change the bundle identifier or import a matching profile."
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        appHeader
                        identityCard
                        optionsCard

                        if let warningMessage {
                            warningCard(warningMessage)
                        }

                        if signing.isSigning || signing.stage == .failed {
                            progressCard
                        }

                        Button {
                            beginSign()
                        } label: {
                            HStack(spacing: 8) {
                                if signing.isSigning {
                                    ProgressView()
                                        .tint(Color.black.opacity(0.75))
                                } else {
                                    Image(systemName: "signature")
                                }
                                Text(signing.isSigning ? "Signing…" : "Sign IPA")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(enabled: canSign))
                        .disabled(!canSign)

                        if let certificate = selectedCertificate, certificate.validity != .expired {
                            Text("The signed IPA is written to Documents/Signed. Keep TolaSIGN open while signing; large IPAs can take a minute.")
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .foregroundStyle(Theme.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Sign IPA")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .disabled(signing.isSigning)
                }
            }
            .onAppear {
                if selectedCertificateID == nil {
                    signing.reset()
                    selectedCertificateID = preferredCertificate?.id
                    prepareDefaultBundleID()
                }
            }
            .onChange(of: selectedCertificateID) { _ in
                prepareDefaultBundleID()
            }
            .onChange(of: activeSheet) { _ in
                if !certificates.certificates.contains(where: { $0.id == selectedCertificateID }) {
                    selectedCertificateID = preferredCertificate?.id
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .certificate:
                    CertificateImportView()
                        .environmentObject(certificates)
                case .result(let signed):
                    SignResultView(signed: signed)
                        .environmentObject(library)
                }
            }
            .alert("Signing failed", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
            .interactiveDismissDisabled(signing.isSigning)
        }
    }

    private var appHeader: some View {
        GlassCard {
            HStack(alignment: .top, spacing: 14) {
                AppIconView(url: app.iconURL, name: app.displayName, size: 66)

                VStack(alignment: .leading, spacing: 5) {
                    Text(app.displayName)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)

                    Text(app.bundleIdentifier)
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Pill(
                            text: app.versionDisplay.isEmpty ? "VERSION ?" : "V\(app.versionDisplay)",
                            color: Theme.info
                        )

                        Text(app.size.formattedBytes)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(Theme.textSecondary)

                        if !app.minimumOS.isEmpty {
                            Text("iOS \(app.minimumOS)+")
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }

                }

                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private var identityCard: some View {
        if let certificate = selectedCertificate {
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("SIGNING IDENTITY")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .tracking(1.2)
                            .foregroundStyle(Theme.textTertiary)
                        Spacer()
                        StatusPill(text: certificate.validity.label, color: validityColor(certificate))
                    }

                    Menu {
                        ForEach(certificates.certificates) { item in
                            Button {
                                selectedCertificateID = item.id
                            } label: {
                                if item.id == certificate.id {
                                    Label(item.displayName, systemImage: "checkmark")
                                } else {
                                    Text(item.displayName)
                                }
                            }
                        }
                        Divider()
                        Button {
                            activeSheet = .certificate
                        } label: {
                            Label("Add certificate", systemImage: "plus")
                        }
                    } label: {
                        HStack(spacing: 11) {
                            ZStack {
                                Circle()
                                    .fill(Theme.accent.opacity(0.10))
                                    .frame(width: 40, height: 40)
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(certificate.displayName)
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(Theme.textPrimary)
                                    .lineLimit(1)
                                Text(certificate.profileName)
                                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(Theme.textSecondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 6)

                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Theme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Theme.stroke, lineWidth: 1)
                        )
                    }

                    HStack(spacing: 14) {
                        Label(certificate.teamID, systemImage: "person.2")
                            .lineLimit(1)
                        Label(certificate.daysRemainingText, systemImage: "calendar")
                        Spacer(minLength: 0)
                    }
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)

                    if certificate.isWildcard {
                        HStack(spacing: 7) {
                            Image(systemName: "asterisk.circle.fill")
                                .foregroundStyle(Theme.info)
                            Text("Wildcard profile: it can sign bundle IDs that match \(certificate.bundleIdentifier).")
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        } else {
            GlassCard {
                VStack(alignment: .leading, spacing: 13) {
                    HStack(spacing: 12) {
                        Image(systemName: "person.badge.key")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(Theme.accent.opacity(0.10)))

                        VStack(alignment: .leading, spacing: 3) {
                            Text("No certificate selected")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.textPrimary)
                            Text("Add a .p12 and its .mobileprovision to sign this app.")
                                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }

                    Button {
                        activeSheet = .certificate
                    } label: {
                        Label("Add certificate", systemImage: "plus")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
        }
    }

    private var optionsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showAdvanced.toggle()
                    }
                } label: {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Advanced options")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.textPrimary)
                            Text("Override the bundle ID, name, or version before signing.")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: showAdvanced ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.textTertiary)
                            .padding(.top, 3)
                    }
                }
                .buttonStyle(.plain)

                if showAdvanced {
                    field("Bundle identifier", text: $options.customBundleIdentifier, placeholder: app.bundleIdentifier, keyboard: .asciiCapable)
                    field("Display name", text: $options.customDisplayName, placeholder: app.displayName, keyboard: .default)
                    field("Version", text: $options.customVersion, placeholder: app.version, keyboard: .numbersAndPunctuation)

                    Toggle("Compress signed IPA", isOn: $options.compressOutput)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                        .tint(Theme.accent)

                    Toggle(isOn: $options.removeExtensions) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Remove app extensions")
                                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(Theme.textPrimary)
                            Text("Fallback for IPAs whose extensions need a separate profile.")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .tint(Theme.accent)
                }
            }
        }
    }

    private var progressCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text(signing.stage.title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(signing.stage == .failed ? Theme.danger : Theme.textPrimary)
                    Spacer()
                    Text("\(Int(signing.stage.progress * 100))%")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                }

                ProgressView(value: signing.stage.progress)
                    .tint(signing.stage == .failed ? Theme.danger : Theme.accent)

                Text(signing.stage.detail)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 5) {
                    ForEach([SigningStage.unpacking, .signing, .packaging, .verifying], id: \.rawValue) { stage in
                        Capsule()
                            .fill(stageColor(stage))
                            .frame(height: 4)
                    }
                }
            }
        }
    }

    private func stageColor(_ stage: SigningStage) -> Color {
        if signing.stage == .failed { return Theme.danger.opacity(0.45) }
        return signing.stage.progress >= stage.progress ? Theme.accent : Theme.stroke
    }

    private func field(
        _ title: String,
        text: Binding<String>,
        placeholder: String,
        keyboard: UIKeyboardType
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(1)
                .foregroundStyle(Theme.textTertiary)
            TextField(placeholder, text: text)
                .keyboardType(keyboard)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.stroke, lineWidth: 1)
                )
        }
    }

    private func warningCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.warning)
            Text(message)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.warning)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.warning.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.warning.opacity(0.18), lineWidth: 1)
        )
    }

    private func prepareDefaultBundleID() {
        guard let certificate = selectedCertificate else { return }
        if !certificate.isWildcard && certificate.bundleIdentifier != app.bundleIdentifier {
            options.customBundleIdentifier = certificate.bundleIdentifier
        } else {
            options.customBundleIdentifier = ""
        }
    }

    private func validityColor(_ certificate: SigningCertificate) -> Color {
        switch certificate.validity {
        case .valid: return Theme.accent
        case .expiringSoon: return Theme.warning
        case .expired: return Theme.danger
        }
    }

    private func beginSign() {
        guard canSign, let certificate = selectedCertificate else { return }
        let selectedOptions = options
        Haptics.tap()

        Task {
            do {
                let secret = try certificates.secret(for: certificate)
                let signed = try await signing.sign(
                    app: app,
                    certificate: certificate,
                    secret: secret,
                    options: selectedOptions,
                    library: library
                )
                activeSheet = .result(signed)
                Haptics.success()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
                Haptics.error()
            }
        }
    }
}

private enum SignFlowSheet: Identifiable, Equatable {
    case certificate
    case result(SignedApp)

    var id: String {
        switch self {
        case .certificate: return "certificate"
        case .result(let signed): return "result-\(signed.id)"
        }
    }
}
