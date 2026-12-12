import Foundation

enum TolaSIGNError: LocalizedError, Sendable {
    case invalidIPA
    case missingPayload
    case missingApp
    case missingInfoPlist
    case invalidProfile
    case profileExpired(Date)
    case invalidP12
    case invalidPassword
    case missingP12Identity
    case certificateMismatch
    case profileMismatch(app: String, profile: String)
    case unsupportedBundleIdentifier(String)
    case signingFailed
    case packagingFailed(String)
    case fileAccess
    case missingCertificateFiles
    case underlying(String)

    var errorDescription: String? {
        switch self {
        case .invalidIPA:
            return "That file is not a valid IPA."
        case .missingPayload:
            return "The IPA has no Payload folder."
        case .missingApp:
            return "The Payload folder does not contain an .app bundle."
        case .missingInfoPlist:
            return "The app bundle has no readable Info.plist."
        case .invalidProfile:
            return "That provisioning profile could not be read."
        case .profileExpired(let date):
            return "This provisioning profile expired on \(date.formatted(date: .abbreviated, time: .omitted))."
        case .invalidP12:
            return "This .p12 could not be read. Try a fresh .p12 export from your signing provider."
        case .invalidPassword:
            return "The password did not unlock the .p12. Enter the password provided with the file, or leave it blank if it has no password."
        case .missingP12Identity:
            return "The .p12 needs a certificate and its matching private key. Export them together and try again."
        case .certificateMismatch:
            return "The .p12 certificate is not one of the certificates inside this profile."
        case .profileMismatch(let app, let profile):
            return "The profile is for “\(profile)”, but this app is “\(app)”."
        case .unsupportedBundleIdentifier(let value):
            return "“\(value)” is not a valid bundle identifier."
        case .signingFailed:
            return "zsign could not sign this app."
        case .packagingFailed(let message):
            return "The signed IPA could not be packaged. \(message)"
        case .fileAccess:
            return "TolaSIGN could not access that file."
        case .missingCertificateFiles:
            return "The certificate files or Keychain password are missing. Import the certificate again."
        case .underlying(let message):
            return message
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .profileMismatch, .unsupportedBundleIdentifier:
            return "Use the bundle identifier from the profile, or import a profile that matches the app."
        case .certificateMismatch:
            return "Export the certificate again, and make sure the profile was generated for that same certificate."
        case .profileExpired:
            return "Renew the provisioning profile in your Apple Developer account, then import it again."
        case .invalidIPA, .missingPayload, .missingApp:
            return "Choose an unencrypted .ipa file whose Payload folder contains the app bundle."
        case .invalidPassword:
            return "Check the password you entered for the .p12 file."
        case .signingFailed:
            return "Check that the profile includes this device, that the certificate matches, and that the IPA is not encrypted."
        default:
            return nil
        }
    }
}
