import CryptoKit
import Foundation
import ZIPFoundation
import Zsign

struct SigningEngine {
    func sign(
        app: ImportedApp,
        certificate: SigningCertificate,
        secret: CertificateSecret,
        request: SigningRequest,
        progress: (SigningStage) -> Void
    ) throws -> SignedApp {
        let fileManager = FileManager.default
        let options = request.options
        let id = UUID()
        let workDirectory = AppPaths.temp.appendingPathComponent("Sign-\(id.uuidString)", isDirectory: true)
        defer { try? fileManager.removeItem(at: workDirectory) }

        progress(.preparing)
        guard fileManager.fileExists(atPath: app.fileURL.path) else { throw TolaSIGNError.invalidIPA }
        guard fileManager.fileExists(atPath: secret.p12URL.path),
              fileManager.fileExists(atPath: secret.profileURL.path) else {
            throw TolaSIGNError.missingCertificateFiles
        }
        guard options.isCustomBundleIdentifierValid else {
            throw TolaSIGNError.unsupportedBundleIdentifier(options.normalizedBundleIdentifier)
        }
        guard options.isCustomVersionValid else {
            throw TolaSIGNError.underlying("The custom version must look like 1.2 or 1.2.3.")
        }

        let profileData = try Data(contentsOf: secret.profileURL)
        let profile = try ProvisioningProfile.parse(data: profileData)
        guard profile.expirationDate > Date() else {
            throw TolaSIGNError.profileExpired(profile.expirationDate)
        }

        try fileManager.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        progress(.unpacking)
        do {
            try fileManager.unzipItem(at: app.fileURL, to: workDirectory)
        } catch {
            throw TolaSIGNError.underlying("Could not unpack the IPA. \(error.localizedDescription)")
        }

        let payload = workDirectory.appendingPathComponent("Payload", isDirectory: true)
        let appURL = try IPAInspector.appBundleURL(in: payload)
        let originalInfo = try AppBundleReader.read(at: appURL)
        let executable = appURL.appendingPathComponent(originalInfo.executable)
        let executableAttributes = try fileManager.attributesOfItem(atPath: executable.path)
        guard executableAttributes[.type] as? FileAttributeType == .typeRegular else {
            throw TolaSIGNError.missingInfoPlist
        }
        if let permissions = executableAttributes[.posixPermissions] as? NSNumber,
           permissions.intValue & 0o100 == 0 {
            try fileManager.setAttributes(
                [.posixPermissions: permissions.intValue | 0o111], ofItemAtPath: executable.path
            )
        }

        let targetBundleID = options.customBundleIdentifier.isEmpty
            ? originalInfo.bundleIdentifier : options.customBundleIdentifier
        guard profile.supports(bundleIdentifier: targetBundleID) else {
            throw TolaSIGNError.profileMismatch(app: targetBundleID, profile: profile.bundleIdentifier)
        }
        if options.removeExtensions {
            for folder in ["PlugIns", "Watch", "Extensions", "AppClips"] {
                let url = appURL.appendingPathComponent(folder)
                if fileManager.fileExists(atPath: url.path) {
                    try fileManager.removeItem(at: url)
                }
            }
        }

        progress(.signing)
        do {
            // The signing library writes its cache relative to the working directory.
            let previousDirectory = fileManager.currentDirectoryPath
            guard fileManager.changeCurrentDirectoryPath(workDirectory.path) else {
                throw TolaSIGNError.fileAccess
            }
            defer { _ = fileManager.changeCurrentDirectoryPath(previousDirectory) }

            guard Zsign.sign(
                appPath: appURL.path,
                provisionPath: secret.profileURL.path,
                p12Path: secret.p12URL.path,
                p12Password: secret.password,
                customIdentifier: options.customBundleIdentifier,
                customName: options.customDisplayName,
                customVersion: options.customVersion,
                removeProvision: false,
                completion: { _ in }
            ) else {
                throw TolaSIGNError.signingFailed
            }
        }

        progress(.verifying)
        let signedInfo = try AppBundleReader.read(at: appURL)
        guard signedInfo.bundleIdentifier == targetBundleID,
              Zsign.checkSigned(appExecutable: appURL.appendingPathComponent(signedInfo.executable).path) else {
            throw TolaSIGNError.signingFailed
        }
        try verifyEmbeddedProfile(profileData, in: appURL)

        progress(.packaging)
        let name = signedInfo.displayName.sanitizedFileName
        let output = AppPaths.signed.appendingPathComponent("\(name)-\(id.uuidString).ipa")
        let staged = workDirectory.appendingPathComponent("signed.ipa")
        let size: Int64
        do {
            try IPAInspector.packageSignedPayload(
                at: payload, appName: appURL.lastPathComponent,
                executable: signedInfo.executable, to: staged, compress: options.compressOutput
            )
            let attributes = try fileManager.attributesOfItem(atPath: staged.path)
            size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
            try fileManager.moveItem(at: staged, to: output)
        } catch {
            throw TolaSIGNError.packagingFailed(error.localizedDescription)
        }

        return SignedApp(
            id: id,
            fileName: output.lastPathComponent,
            displayName: signedInfo.displayName,
            bundleIdentifier: signedInfo.bundleIdentifier,
            version: signedInfo.version,
            build: signedInfo.build,
            size: size,
            signedAt: Date(),
            certificateName: certificate.displayName,
            iconFileName: app.iconFileName,
            signingRequest: request,
            usesEnterpriseProfile: profile.isEnterprise
        )
    }

    private func verifyEmbeddedProfile(_ profile: Data, in app: URL) throws {
        let embedded = app.appendingPathComponent("embedded.mobileprovision")
        let resources = app.appendingPathComponent("_CodeSignature/CodeResources")
        let propertyList = try PropertyListSerialization.propertyList(
            from: Data(contentsOf: resources), options: [], format: nil
        ) as? [String: Any]
        let files = propertyList?["files2"] as? [String: [String: Any]]
        let hash = files?["embedded.mobileprovision"]?["hash2"] as? Data
        guard (try? Data(contentsOf: embedded)) == profile,
              hash == Data(SHA256.hash(data: profile)) else {
            throw TolaSIGNError.underlying("The selected provisioning profile was not sealed into the signature.")
        }
    }
}
