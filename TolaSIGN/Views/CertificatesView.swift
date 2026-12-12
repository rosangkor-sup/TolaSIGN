import SwiftUI

struct CertificatesView: View {
    @EnvironmentObject private var certificates: CertificateStore
    @EnvironmentObject private var router: AppRouter

    @State private var activeSheet: CertificateSheet?

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header

                        if certificates.certificates.isEmpty {
                            GlassCard {
                                EmptyStateView(
                                    icon: "person.badge.key",
                                    title: "No certificates yet",
                                    message: "Import a .p12 and the matching .mobileprovision to start signing.",
                                    actionTitle: "Add certificate"
                                ) {
                                    activeSheet = .importCertificate
                                }
                            }
                        } else {
                            VStack(spacing: 11) {
                                ForEach(certificates.certificates) { certificate in
                                    Button {
                                        Haptics.tap()
                                        activeSheet = .detail(certificate)
                                    } label: {
                                        CertificateCard(certificate: certificate)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        infoCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 30)
                }
            }
            .navigationBarHidden(true)
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .importCertificate:
                    CertificateImportView()
                        .environmentObject(certificates)
                case .detail(let certificate):
                    CertificateDetailView(certificate: certificate)
                        .environmentObject(certificates)
                        .environmentObject(router)
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Certificates")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text("Signing identities stored on this iPhone.")
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
            }

            Spacer()

            Button {
                Haptics.tap()
                activeSheet = .importCertificate
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 42, height: 42)
                    .background(
                        Circle()
                            .fill(Theme.accent.opacity(0.11))
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Theme.accent.opacity(0.22), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 6)
    }

    private var infoCard: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text("TolaSIGN checks that the .p12 belongs to the profile before saving. A profile must include this iPhone's UDID for development and ad hoc installs.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.accent.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.accent.opacity(0.14), lineWidth: 1)
        )
    }
}

private enum CertificateSheet: Identifiable {
    case importCertificate
    case detail(SigningCertificate)

    var id: String {
        switch self {
        case .importCertificate: return "import"
        case .detail(let certificate): return "detail-\(certificate.id)"
        }
    }
}

private struct CertificateCard: View {
    let certificate: SigningCertificate

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.10))
                        .frame(width: 44, height: 44)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 18, weight: .semibold))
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

                StatusPill(text: certificate.validity.label, color: validityColor)
            }

            Hairline()

            HStack(spacing: 14) {
                Label(certificate.teamID, systemImage: "person.2")
                    .lineLimit(1)
                Label(certificate.isWildcard ? "Wildcard" : "Explicit", systemImage: "app.badge")
                Spacer(minLength: 6)
                Text(certificate.daysRemainingText)
                    .foregroundStyle(validityColor)
            }
            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.textSecondary)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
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
