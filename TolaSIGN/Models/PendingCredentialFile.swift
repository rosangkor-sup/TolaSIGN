import Foundation

struct PendingCredentialFile: Identifiable, Sendable {
    enum Kind: Sendable {
        case p12
        case provision
        case certificate
    }

    let id = UUID()
    let fileName: String
    let data: Data
    let kind: Kind

    static func read(from url: URL) async throws -> Self {
        guard let kind = kind(forExtension: url.pathExtension) else {
            throw TolaSIGNError.underlying(
                "Choose a .p12 or .pfx signing identity, a .mobileprovision or .provisionprofile profile, or a .cer, .crt, or .der public certificate."
            )
        }

        return try await Task.detached(priority: .userInitiated) {
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            var coordinationError: NSError?
            var readResult: Result<Data, Error>?
            NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readableURL in
                readResult = Result { try Data(contentsOf: readableURL) }
            }
            if let coordinationError {
                throw coordinationError
            }
            guard let data = try readResult?.get(), !data.isEmpty else {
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
