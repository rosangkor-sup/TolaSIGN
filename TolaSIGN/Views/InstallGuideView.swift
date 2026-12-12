import SwiftUI

struct InstallGuideView: View {
    let signed: SignedApp

    @Environment(\.dismiss) private var dismiss
    @State private var showShare = false
    @State private var showWirelessInstall = false

    var body: some View {
        NavigationStack {
            Form {
                Section("On this iPhone") {
                    Button {
                        showShare = true
                    } label: {
                        Label("Choose an IPA installer", systemImage: "arrow.down.app")
                    }
                    Text("Share the IPA to an installed app that accepts it. In SideStore or AltStore, you can also use + under My Apps to select the saved IPA in Files.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                    if signed.usesEnterpriseProfile == true {
                        Button {
                            showWirelessInstall = true
                        } label: {
                            Label("Install from HTTPS", systemImage: "wifi")
                        }
                        Text("Apple’s wireless installer requires your signed IPA and manifest on a trusted HTTPS server.")
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }

                Section("From a computer") {
                    Button {
                        showShare = true
                    } label: {
                        Label("Share signed IPA", systemImage: "square.and.arrow.up")
                    }
                    Text("Transfer the signed IPA to a computer and use your installer, such as Apple Configurator or Sideloadly.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }

                Section("Saved file") {
                    Text(signed.fileName)
                        .font(.footnote)
                        .textSelection(.enabled)
                    Text("Files → On My iPhone → TolaSIGN → Signed")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .navigationTitle("Install \(signed.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .sheet(isPresented: $showShare) {
                ActivityView(items: [signed.fileURL])
            }
            .sheet(isPresented: $showWirelessInstall) {
                WirelessInstallView(signed: signed)
            }
        }
    }
}
