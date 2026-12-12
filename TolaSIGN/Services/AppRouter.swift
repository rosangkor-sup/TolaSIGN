import Combine
import Foundation

@MainActor
final class AppRouter: ObservableObject {
    @Published var selectedTab: Int = 0
    @Published var appToSign: ImportedApp?
    @Published var showCertificateImport: Bool = false
    @Published var pendingCredentialFile: PendingCredentialFile?
}
