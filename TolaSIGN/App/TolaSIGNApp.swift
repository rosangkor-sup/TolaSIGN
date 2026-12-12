import SwiftUI

@main
struct TolaSIGNApp: App {
    @StateObject private var library = AppLibrary()
    @StateObject private var certificates = CertificateStore()
    @StateObject private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(certificates)
                .environmentObject(router)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}
