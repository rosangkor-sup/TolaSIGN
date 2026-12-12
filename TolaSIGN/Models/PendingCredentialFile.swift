import Foundation

struct PendingCredentialFile: Identifiable, Sendable {
    enum Kind: Hashable, Sendable {
        case p12
        case provision
        case certificate
    }

    let id = UUID()
    let fileName: String
    let data: Data
    let kind: Kind

    static func read(from url: URL, isPickerCopy: Bool = false) async throws -> Self {
        return try await Task.detached(priority: .userInitiated) {
            defer {
                if isPickerCopy {
                    AppPaths.discardTemporaryPickerCopy(at: url)
                }
            }

            guard let kind = kind(forExtension: url.pathExtension) else {
                throw TolaSIGNError.underlying(
                    "Choose a .p12 or .pfx signing identity, a .mobileprovision or .provisionprofile profile, or a .cer, .crt, or .der public certificate."
                )
            }
            let data: Data
            if isPickerCopy {
                data = try Data(contentsOf: url)
            } else {
                data = try AppPaths.withCoordinatedRead(at: url) { try Data(contentsOf: $0) }
            }
            guard !data.isEmpty else {
                throw TolaSIGNError.fileAccess
            }

            return Self(fileName: url.lastPathComponent, data: data, kind: kind)
        }.value
    }

    private static func kind(forExtension pathExtension: String) -> Kind? {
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
