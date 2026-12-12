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
                    removePickerCopy(at: url)
                }
            }

            guard let kind = kind(forExtension: url.pathExtension) else {
                throw TolaSIGNError.underlying(
                    "Choose a .p12 or .pfx signing identity, a .mobileprovision or .provisionprofile profile, or a .cer, .crt, or .der public certificate."
                )
            }
            let data = try isPickerCopy ? Data(contentsOf: url) : readExternalFile(at: url)
            guard !data.isEmpty else {
                throw TolaSIGNError.fileAccess
            }

            return Self(fileName: url.lastPathComponent, data: data, kind: kind)
        }.value
    }

    private static func removePickerCopy(at url: URL) {
        let fileManager = FileManager.default
        let temporaryDirectory = fileManager.temporaryDirectory.resolvingSymlinksInPath()
        let parent = url.resolvingSymlinksInPath().deletingLastPathComponent()
        guard parent.pathComponents.starts(with: temporaryDirectory.pathComponents) else { return }
        try? fileManager.removeItem(at: url)
    }

    private static func readExternalFile(at url: URL) throws -> Data {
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
        guard let readResult else { throw TolaSIGNError.fileAccess }
        return try readResult.get()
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
