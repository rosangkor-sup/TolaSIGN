import Combine
import Foundation

@MainActor
final class CertificateStore: ObservableObject {
    @Published private(set) var certificates: [SigningCertificate] = []

    private let fileManager = FileManager.default
    private var indexURL: URL {
        AppPaths.support.appendingPathComponent("certificates.json")
    }

    init() {
        do {
            try AppPaths.prepare()
        } catch {
            print("TolaSIGN: could not prepare app folders: \(error)")
        }
        load()
    }

    var preferredCertificate: SigningCertificate? {
        certificates.first(where: { $0.validity != .expired }) ?? certificates.first
    }

    func importCertificate(
        p12Data: Data,
        profileData: Data,
        password: String,
        displayName: String
    ) throws -> SigningCertificate {
        let inspection = try CertificateInspector.inspect(p12Data: p12Data, password: password)
        let profile = try ProvisioningProfile.parse(data: profileData)

        guard profile.expirationDate > Date() else {
            throw TolaSIGNError.profileExpired(profile.expirationDate)
        }

        if let certificateTeam = inspection.teamID,
           !profile.teamID.isEmpty,
           certificateTeam != profile.teamID {
            throw TolaSIGNError.certificateMismatch
        }

        if !profile.developerCertificates.isEmpty {
            let matches = profile.developerCertificates.contains(where: { $0 == inspection.certificateData })
            guard matches else {
                throw TolaSIGNError.certificateMismatch
            }
        }

        let id = UUID()
        let directory = AppPaths.certificates.appendingPathComponent(id.uuidString, isDirectory: true)
        let p12FileName = "identity.p12"
        let profileFileName = "profile.mobileprovision"
        let p12URL = directory.appendingPathComponent(p12FileName)
        let profileURL = directory.appendingPathComponent(profileFileName)

        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            try p12Data.write(to: p12URL, options: [.atomic, .completeFileProtection])
            try profileData.write(to: profileURL, options: [.atomic, .completeFileProtection])
            try KeychainStore.savePassword(password, for: id)
        } catch {
            try? fileManager.removeItem(at: directory)
            throw error
        }

        let resolvedName = displayName.trimmed.isEmpty
            ? defaultDisplayName(for: profile, inspection: inspection)
            : displayName.trimmed

        let certificate = SigningCertificate(
            id: id,
            displayName: resolvedName,
            certificateCommonName: inspection.certificateCommonName,
            teamID: profile.teamID,
            profileName: profile.name,
            applicationIdentifier: profile.applicationIdentifier,
            bundleIdentifier: profile.bundleIdentifier,
            isWildcard: profile.isWildcard,
            provisionsAllDevices: profile.provisionsAllDevices,
            getTaskAllow: profile.getTaskAllow,
            deviceCount: profile.deviceCount,
            profileExpiration: profile.expirationDate,
            createdAt: Date(),
            p12FileName: p12FileName,
            profileFileName: profileFileName
        )

        certificates.insert(certificate, at: 0)
        save()
        return certificate
    }

    func secret(for certificate: SigningCertificate) throws -> CertificateSecret {
        let directory = AppPaths.certificates.appendingPathComponent(certificate.id.uuidString, isDirectory: true)
        let p12URL = directory.appendingPathComponent(certificate.p12FileName)
        let profileURL = directory.appendingPathComponent(certificate.profileFileName)

        guard fileManager.fileExists(atPath: p12URL.path),
              fileManager.fileExists(atPath: profileURL.path) else {
            throw TolaSIGNError.missingCertificateFiles
        }

        guard let password = KeychainStore.password(for: certificate.id) else {
            throw TolaSIGNError.missingCertificateFiles
        }

        return CertificateSecret(p12URL: p12URL, profileURL: profileURL, password: password)
    }

    func delete(_ certificate: SigningCertificate) {
        let directory = AppPaths.certificates.appendingPathComponent(certificate.id.uuidString, isDirectory: true)
        try? fileManager.removeItem(at: directory)
        KeychainStore.deletePassword(for: certificate.id)
        certificates.removeAll(where: { $0.id == certificate.id })
        save()
    }

    private func defaultDisplayName(for profile: ProvisioningProfile, inspection: P12Inspection) -> String {
        if let colon = inspection.certificateCommonName.firstIndex(of: ":") {
            let suffix = String(inspection.certificateCommonName[inspection.certificateCommonName.index(after: colon)...])
                .trimmed
            if !suffix.isEmpty { return suffix }
        }
        return profile.name
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL) else { return }
        guard let decoded = try? JSONDecoder().decode([SigningCertificate].self, from: data) else { return }
        certificates = decoded
    }

    private func save() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(certificates)
            try data.write(to: indexURL, options: [.atomic, .completeFileProtection])
        } catch {
            print("TolaSIGN: could not save certificates: \(error)")
        }
    }
}
