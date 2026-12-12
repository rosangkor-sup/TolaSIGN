import SwiftUI

@main
struct TolaSIGNApp: App {
    @StateObject private var library = AppLibrary()
    @StateObject private var certificates = CertificateStore()
    @StateObject private var router = AppRouter()
    @StateObject private var signing = SigningService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(certificates)
                .environmentObject(router)
                .environmentObject(signing)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}
