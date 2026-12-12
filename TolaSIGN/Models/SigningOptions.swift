import Foundation

struct SigningOptions: Codable, Equatable, Sendable {
    var customBundleIdentifier: String = ""
    var customDisplayName: String = ""
    var customVersion: String = ""
    var removeExtensions: Bool = false
    var compressOutput: Bool = false

    var normalized: Self {
        var options = self
        options.customBundleIdentifier = normalizedBundleIdentifier
        options.customDisplayName = normalizedDisplayName
        options.customVersion = normalizedVersion
        return options
    }

    var normalizedBundleIdentifier: String {
        customBundleIdentifier.trimmed
    }

    var normalizedDisplayName: String {
        customDisplayName.trimmed
    }

    var normalizedVersion: String {
        customVersion.trimmed
    }

    var isCustomBundleIdentifierValid: Bool {
        let value = normalizedBundleIdentifier
        guard !value.isEmpty else { return true }
        guard value.count <= 155 else { return false }
        let pattern = #"^[A-Za-z0-9][A-Za-z0-9.-]*[A-Za-z0-9]$"#
        return value.range(of: pattern, options: .regularExpression) != nil && !value.contains("..")
    }

    var isCustomVersionValid: Bool {
        let value = normalizedVersion
        guard !value.isEmpty else { return true }
        return value.range(of: #"^[0-9]+(\.[0-9]+){0,3}$"#, options: .regularExpression) != nil
    }
}

struct SigningRequest: Codable, Equatable, Sendable {
    let sourceID: UUID
    let sourceSize: Int
    let sourceModifiedAt: Date
    let certificateID: UUID
    let options: SigningOptions

    init(app: ImportedApp, certificate: SigningCertificate, options: SigningOptions) throws {
        let file = try app.fileURL.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        guard let size = file.fileSize, let modifiedAt = file.contentModificationDate else {
            throw TolaSIGNError.invalidIPA
        }
        sourceID = app.id
        sourceSize = size
        sourceModifiedAt = modifiedAt
        certificateID = certificate.id
        self.options = options.normalized
    }
}

enum SigningStage: String, Sendable {
    case idle
    case preparing
    case unpacking
    case signing
    case packaging
    case verifying
    case done
    case failed

    var title: String {
        switch self {
        case .idle: return "Ready"
        case .preparing: return "Preparing"
        case .unpacking: return "Unpacking IPA"
        case .signing: return "Signing bundle"
        case .packaging: return "Packaging IPA"
        case .verifying: return "Verifying signature"
        case .done: return "Signed"
        case .failed: return "Failed"
        }
    }

    var detail: String {
        switch self {
        case .idle: return "Choose a certificate and sign."
        case .preparing: return "Checking the app, profile, and certificate."
        case .unpacking: return "Extracting Payload into a private working folder."
        case .signing: return "zsign is replacing the signature and embedding the profile."
        case .packaging: return "Writing the signed Payload to an IPA."
        case .verifying: return "Checking the new signature and bundle identifier."
        case .done: return "Your signed IPA is ready to export or install."
        case .failed: return "Something went wrong. Check the message below."
        }
    }

    var progress: Double {
        switch self {
        case .idle: return 0
        case .preparing: return 0.08
        case .unpacking: return 0.24
        case .signing: return 0.58
        case .packaging: return 0.90
        case .verifying: return 0.78
        case .done: return 1
        case .failed: return 0
        }
    }
}
