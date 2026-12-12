import SwiftUI

struct SignedAppDetailView: View {
    let app: SignedApp

    @EnvironmentObject private var library: AppLibrary
    @Environment(\.dismiss) private var dismiss

    @State private var activeSheet: SignedAppSheet?
    @State private var showDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header

                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                sectionTitle("Package")
                                InfoRow(label: "Bundle ID", value: app.bundleIdentifier, monospaced: true)
                                Hairline()
                                InfoRow(label: "Version", value: app.versionDisplay)
                                Hairline()
                                InfoRow(label: "Size", value: app.size.formattedBytes)
                                Hairline()
                                InfoRow(label: "Signed", value: app.signedAt.shortDateTime)
                            }
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 12) {
                                sectionTitle("Signature")
                                InfoRow(label: "Certificate", value: app.certificateName)
                                Hairline()
                                InfoRow(label: "File", value: app.fileName, monospaced: true)
                            }
                        }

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
                                Label("Install on iPhone", systemImage: "arrow.down.app")
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }

                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Label("Delete signed IPA", systemImage: "trash")
                        }
                        .buttonStyle(SecondaryButtonStyle(destructive: true))

                        Text("Deleting this removes the signed .ipa from TolaSIGN. The original imported IPA is kept.")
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
            .navigationTitle("Signed app")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .share:
                    ActivityView(items: [app.fileURL])
                case .install:
                    InstallGuideView(signed: app)
                }
            }
            .alert("Delete signed IPA?", isPresented: $showDeleteConfirmation) {
                Button("Delete", role: .destructive) {
                    Haptics.warning()
                    library.delete(app)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The signed file will be removed from this iPhone.")
            }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            AppIconView(url: app.iconURL, name: app.displayName, size: 64)

            VStack(alignment: .leading, spacing: 4) {
                Text(app.displayName)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                Text(app.bundleIdentifier)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .tracking(1.2)
            .foregroundStyle(Theme.textTertiary)
    }
}

private enum SignedAppSheet: String, Identifiable {
    case share
    case install

    var id: String { rawValue }
}
