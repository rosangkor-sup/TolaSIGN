import SwiftUI
import UIKit

struct InstallGuideView: View {
    let signed: SignedApp

    @Environment(\.dismiss) private var dismiss
    @State private var showShare = false
    @State private var showWhy = false

    private var canOpenSideStore: Bool {
        guard let url = URL(string: "sidestore://") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }



    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        warning

                        InstallOptionCard(
                            icon: "arrow.triangle.2.circlepath",
                            title: "SideStore or AltStore",
                            tag: "Recommended",
                            detail: "Share the signed IPA into SideStore, or use its Files import. This keeps re-signing and installing on the device once pairing is set up.",
                            buttonTitle: canOpenSideStore ? "Open SideStore" : "Share IPA",
                            action: {
                                if canOpenSideStore, let url = URL(string: "sidestore://") {
                                    UIApplication.shared.open(url)
                                } else {
                                    showShare = true
                                }
                            }
                        )

                        InstallOptionCard(
                            icon: "desktopcomputer",
                            title: "Sideloadly",
                            tag: "Windows or Mac",
                            detail: "Connect the iPhone, drag in the signed IPA, and select the same certificate. Sideloadly performs the install over USB.",
                            buttonTitle: "Share IPA",
                            action: { showShare = true }
                        )

                        InstallOptionCard(
                            icon: "apple.logo",
                            title: "Finder or Apple Configurator",
                            tag: "Mac",
                            detail: "Open the signed IPA with Apple Configurator, or use Finder's device pane. The profile must include this device.",
                            buttonTitle: nil,
                            action: nil
                        )

                        InstallOptionCard(
                            icon: "wand.and.stars",
                            title: "TrollStore",
                            tag: "Supported iOS versions only",
                            detail: "If TrollStore is already installed and your iOS version is supported, open the IPA with TrollStore for a permanent install.",
                            buttonTitle: "Share IPA",
                            action: { showShare = true }
                        )

                        checklist

                        GlassCard {
                            DisclosureGroup(isExpanded: $showWhy) {
                                Text("iOS gives sandboxed apps no public API to install another app. OTA installation needs an HTTPS manifest signed by a certificate the device trusts, and pairing-based installation needs a VPN plus a lockdown pairing file. Both are separate setups, so TolaSIGN does the part it can do safely: produce a correctly signed IPA and hand it to an installer.")
                                    .font(.system(size: 11.5, weight: .regular, design: .rounded))
                                    .foregroundStyle(Theme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.top, 8)
                            } label: {
                                Text("Why can't TolaSIGN install it directly?")
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Theme.textPrimary)
                            }
                            .tint(Theme.accent)
                        }

                        Button {
                            Haptics.tap()
                            showShare = true
                        } label: {
                            Label("Share signed IPA", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(PrimaryButtonStyle())

                        Text("Signed with \(signed.certificateName) · \(signed.size.formattedBytes)")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(Theme.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Install")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .sheet(isPresented: $showShare) {
                ActivityView(items: [signed.fileURL])
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("One last handoff")
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
            Text("Your IPA is signed. iOS still needs an installer to put it on the Home Screen.")
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var warning: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.warning)
            Text("A stock, sandboxed iOS app cannot silently install another app. TolaSIGN prepares the signed IPA; use one of the paths below.")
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

    private var checklist: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("BEFORE YOU INSTALL")
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(Theme.textTertiary)

                check("The profile includes this iPhone's UDID (development and ad hoc).")
                check("The signing certificate is trusted on the iPhone.")
                check("Developer Mode is on (iOS 16 and later) if this is a development build.")
                check("A free Apple account signature expires after 7 days; a paid account lasts longer.")
            }
        }
    }

    private func check(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct InstallOptionCard: View {
    let icon: String
    let title: String
    let tag: String?
    let detail: String
    let buttonTitle: String?
    let action: (() -> Void)?

    var body: some View {
        GlassCard {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.accent.opacity(0.09)))

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        Text(title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                        if let tag {
                            Text(tag.uppercased())
                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                .tracking(0.6)
                                .foregroundStyle(Theme.accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Theme.accent.opacity(0.09)))
                        }
                    }

                    Text(detail)
                        .font(.system(size: 11.5, weight: .regular, design: .rounded))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let buttonTitle, let action {
                        Button(buttonTitle, action: action)
                            .buttonStyle(CompactButtonStyle())
                            .padding(.top, 2)
                    }
                }

                Spacer(minLength: 0)
            }
        }
    }
}
