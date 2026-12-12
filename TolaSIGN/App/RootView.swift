import Foundation
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var library: AppLibrary
    @EnvironmentObject private var certificates: CertificateStore
    @EnvironmentObject private var router: AppRouter

    @State private var importError: String?
    @State private var showImportError = false
    @State private var sharedIPAImports = 0

    var body: some View {
        TabView(selection: $router.selectedTab) {
            HomeView()
                .tabItem {
                    Label("Sign", systemImage: "signature")
                }
                .tag(0)

            LibraryView()
                .tabItem {
                    Label("Library", systemImage: "square.stack.3d.up.fill")
                }
                .tag(1)

            CertificatesView()
                .tabItem {
                    Label("Certificates", systemImage: "checkmark.seal.fill")
                }
                .tag(2)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(3)
        }
        .tint(Theme.accent)
        .overlay(alignment: .top) {
            if sharedIPAImports > 0 {
                ProgressView("Importing IPA…")
                    .padding(14)
                    .background(Theme.backgroundLift, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.top, 8)
            }
        }
        .onOpenURL { url in
            guard url.isFileURL else { return }
            Task {
                await open(url)
            }
        }
        .sheet(item: $router.pendingCredentialFile) { pending in
            CertificateImportView(initialFile: pending)
                .environmentObject(certificates)
        }
        .alert("Could not import file", isPresented: $showImportError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "Unknown error")
        }
    }

    private func open(_ url: URL) async {
        let pathExtension = url.pathExtension.lowercased()

        do {
            switch pathExtension {
            case "ipa":
                sharedIPAImports += 1
                defer { sharedIPAImports -= 1 }
                let app = try await library.importIPA(from: url)
                router.selectedTab = 0
                router.appToSign = app
            case "p12", "pfx", "mobileprovision", "provisionprofile", "cer", "crt", "der":
                router.pendingCredentialFile = try await PendingCredentialFile.read(from: url)
            default:
                throw TolaSIGNError.underlying(
                    "TolaSIGN can open .ipa, .p12, .mobileprovision, and .cer files."
                )
            }
            Haptics.success()
        } catch {
            importError = error.localizedDescription
            showImportError = true
            Haptics.error()
        }
    }
}
