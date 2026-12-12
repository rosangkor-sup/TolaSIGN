import Foundation
import ZIPFoundation
import Zsign

struct SigningEngine {
    func sign(
        app: ImportedApp,
        certificate: SigningCertificate,
        secret: CertificateSecret,
        options: SigningOptions,
        progress: @escaping (SigningStage) -> Void
    ) throws -> SignedApp {
        let fileManager = FileManager.default
        let workDirectory = AppPaths.temp
            .appendingPathComponent("Sign-\(UUID().uuidString)", isDirectory: true)
        defer {
            try? fileManager.removeItem(at: workDirectory)
        }

        progress(.preparing)

        guard fileManager.fileExists(atPath: app.fileURL.path) else {
            throw TolaSIGNError.invalidIPA
        }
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

        let profile: ProvisioningProfile
        do {
            let profileData = try Data(contentsOf: secret.profileURL)
            profile = try ProvisioningProfile.parse(data: profileData)
        } catch let error as TolaSIGNError {
            throw error
        } catch {
            throw TolaSIGNError.invalidProfile
        }

        guard profile.expirationDate > Date() else {
            throw TolaSIGNError.profileExpired(profile.expirationDate)
        }

        try fileManager.createDirectory(at: workDirectory, withIntermediateDirectories: true)

        // zsign writes its cache relative to the process working directory.
        // Point that at the temporary job folder so it is cleaned up with the job.
        let previousWorkingDirectory = fileManager.currentDirectoryPath
        _ = fileManager.changeCurrentDirectoryPath(workDirectory.path)
        defer {
            _ = fileManager.changeCurrentDirectoryPath(previousWorkingDirectory)
        }

        progress(.unpacking)
        do {
            try fileManager.unzipItem(at: app.fileURL, to: workDirectory)
        } catch {
            throw TolaSIGNError.invalidIPA
        }

        let payloadURL = workDirectory.appendingPathComponent("Payload", isDirectory: true)
        guard fileManager.fileExists(atPath: payloadURL.path) else {
            throw TolaSIGNError.missingPayload
        }

        let appURL = try IPAInspector.appBundleURL(in: payloadURL)
        var bundleInfo = try AppBundleReader.read(at: appURL)

        let targetBundleIdentifier = options.normalizedBundleIdentifier.isEmpty
            ? bundleInfo.bundleIdentifier
            : options.normalizedBundleIdentifier

        guard profile.supports(bundleIdentifier: targetBundleIdentifier) else {
            throw TolaSIGNError.profileMismatch(
                app: targetBundleIdentifier,
                profile: certificate.bundleIdentifier
            )
        }

        if options.removeExtensions {
            for folder in ["PlugIns", "Watch", "Extensions", "AppClips"] {
                try? fileManager.removeItem(at: appURL.appendingPathComponent(folder))
            }
        }

        progress(.signing)
        let signed = Zsign.sign(
            appPath: appURL.path,
            provisionPath: secret.profileURL.path,
            p12Path: secret.p12URL.path,
            p12Password: secret.password,
            entitlementsPath: "",
            customIdentifier: options.normalizedBundleIdentifier,
            customName: options.normalizedDisplayName,
            customVersion: options.normalizedVersion,
            adhoc: false,
            // The wrapper's removeProvision flag has had inconsistent semantics
            // across zsign builds. Sign first, then write the profile ourselves
            // below so the final .app always contains embedded.mobileprovision.
            removeProvision: false,
            completion: { _ in }
        )

        guard signed else {
            throw TolaSIGNError.signingFailed
        }

        progress(.verifying)
        bundleInfo = try AppBundleReader.read(at: appURL)
        guard bundleInfo.bundleIdentifier == targetBundleIdentifier else {
            throw TolaSIGNError.underlying(
                "The signature was created, but the bundle identifier is still \(bundleInfo.bundleIdentifier)."
            )
        }

        // Different zsign builds interpret the "removeProvision" flag
        // differently. Enforce the outcome we need: the profile must be inside
        // the .app before it is packaged.
        let embeddedProfileURL = appURL.appendingPathComponent("embedded.mobileprovision")
        if let profileData = try? Data(contentsOf: secret.profileURL) {
            try? profileData.write(to: embeddedProfileURL, options: .atomic)
        }
        guard fileManager.fileExists(atPath: embeddedProfileURL.path) else {
            throw TolaSIGNError.signingFailed
        }

        let executableURL = appURL.appendingPathComponent(bundleInfo.executable)
        guard Zsign.checkSigned(appExecutable: executableURL.path) else {
            throw TolaSIGNError.signingFailed
        }

        progress(.packaging)
        removeZsignCache(in: workDirectory)

        let outputName = options.normalizedDisplayName.isEmpty
            ? bundleInfo.displayName
            : options.normalizedDisplayName
        let outputURL = AppPaths.uniqueFileURL(
            in: AppPaths.signed,
            baseName: "\(outputName)-TolaSIGN",
            pathExtension: "ipa"
        )

        do {
            try fileManager.zipItem(
                at: workDirectory,
                to: outputURL,
                shouldKeepParent: false,
                compressionMethod: .deflate
            )
        } catch {
            try? fileManager.removeItem(at: outputURL)
            throw TolaSIGNError.packagingFailed(error.localizedDescription)
        }

        let size: Int64
        if let attributes = try? fileManager.attributesOfItem(atPath: outputURL.path),
           let number = attributes[.size] as? NSNumber {
            size = number.int64Value
        } else {
            size = 0
        }

        return SignedApp(
            id: UUID(),
            fileName: outputURL.lastPathComponent,
            displayName: outputName,
            bundleIdentifier: bundleInfo.bundleIdentifier,
            version: bundleInfo.version,
            build: bundleInfo.build,
            size: size,
            signedAt: Date(),
            certificateName: certificate.displayName,
            iconFileName: app.iconFileName
        )
    }

    private func removeZsignCache(in directory: URL) {
        let fileManager = FileManager.default
        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: []
        ) else { return }

        var targets: [URL] = []
        for case let url as URL in enumerator {
            if url.lastPathComponent == ".zsign_cache" {
                targets.append(url)
                enumerator.skipDescendants()
            }
        }
        for target in targets {
            try? fileManager.removeItem(at: target)
        }
    }
}
