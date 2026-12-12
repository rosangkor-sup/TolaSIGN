import SwiftUI

struct RootView: View {
    @EnvironmentObject private var library: AppLibrary
    @EnvironmentObject private var router: AppRouter

    @State private var importError: String?
    @State private var showImportError = false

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
        .onOpenURL { url in
            guard url.isFileURL else { return }
            Task {
                do {
                    let app = try await library.importIPA(from: url)
                    router.selectedTab = 0
                    router.appToSign = app
                    Haptics.success()
                } catch {
                    importError = error.localizedDescription
                    showImportError = true
                    Haptics.error()
                }
            }
        }
        .alert("Could not import IPA", isPresented: $showImportError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "Unknown error")
        }
    }
}
