import Foundation

struct PendingCredentialFile: Identifiable {
    enum Kind: String {
        case p12
        case provision
        case certificate
    }

    let id = UUID()
    let fileName: String
    let data: Data
    let kind: Kind

    static func kind(forExtension pathExtension: String) -> Kind? {
        switch pathExtension.lowercased() {
        case "p12", "pfx":
            return .p12
        case "mobileprovision", "provisionprofile":
            return .provision
        case "cer", "crt", "der":
            return .certificate
        default:
            return nil
        }
    }
}
