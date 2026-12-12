import Foundation

struct ImportedApp: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var originalFileName: String
    var storedFileName: String
    var displayName: String
    var bundleIdentifier: String
    var version: String
    var build: String
    var minimumOS: String
    var size: Int64
    var importedAt: Date
    var iconFileName: String?

    var fileURL: URL {
        AppPaths.imports.appendingPathComponent(storedFileName)
    }

    var iconURL: URL? {
        iconFileName.map { AppPaths.icons.appendingPathComponent($0) }
    }

    var versionDisplay: String {
        let shortVersion = version.trimmed
        let buildNumber = build.trimmed
        if shortVersion.isEmpty {
            return buildNumber.isEmpty ? "—" : buildNumber
        }
        if buildNumber.isEmpty || buildNumber == shortVersion {
            return shortVersion
        }
        return "\(shortVersion) (\(buildNumber))"
    }
}

struct SignedApp: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var fileName: String
    var displayName: String
    var bundleIdentifier: String
    var version: String
    var build: String
    var size: Int64
    var signedAt: Date
    var certificateName: String
    var iconFileName: String?
    var signingRequest: SigningRequest? = nil
    var usesEnterpriseProfile: Bool? = nil

    var fileURL: URL {
        AppPaths.signed.appendingPathComponent(fileName)
    }

    var iconURL: URL? {
        iconFileName.map { AppPaths.icons.appendingPathComponent($0) }
    }

    var versionDisplay: String {
        let shortVersion = version.trimmed
        let buildNumber = build.trimmed
        if shortVersion.isEmpty {
            return buildNumber.isEmpty ? "—" : buildNumber
        }
        if buildNumber.isEmpty || buildNumber == shortVersion {
            return shortVersion
        }
        return "\(shortVersion) (\(buildNumber))"
    }
}

struct LibraryData: Codable, Sendable {
    var imported: [ImportedApp] = []
    var signed: [SignedApp] = []
}
