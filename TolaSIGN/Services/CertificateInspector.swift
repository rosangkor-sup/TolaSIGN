import Foundation
import Security

struct P12Inspection: Sendable {
    let certificateCommonName: String
    let teamID: String?
    let certificateData: Data
    let identityCount: Int
}

enum CertificateInspector {
    static func inspect(p12Data: Data, password: String) throws -> P12Inspection {
        var items: CFArray?
        let options = [kSecImportExportPassphrase as String: password] as CFDictionary
        let status = SecPKCS12Import(p12Data as CFData, options, &items)

        guard status == errSecSuccess else {
            if status == errSecAuthFailed || status == errSecPkcs12VerifyFailure {
                throw TolaSIGNError.invalidPassword
            }
            throw TolaSIGNError.underlying("Could not open the .p12 (Security status \(status)).")
        }

        guard let array = items as? [[String: Any]], !array.isEmpty else {
            throw TolaSIGNError.invalidPassword
        }

        guard let first = array.first,
              let identityValue = first[kSecImportItemIdentity as String] else {
            throw TolaSIGNError.underlying("The .p12 does not contain a signing identity.")
        }

        // SecPKCS12Import always stores a SecIdentity under this key. A
        // conditional downcast to a CoreFoundation type is a compile error in
        // newer Swift versions, so force the cast after checking the key.
        let identity = identityValue as! SecIdentity

        var certificate: SecCertificate?
        let copyStatus = SecIdentityCopyCertificate(identity, &certificate)
        guard copyStatus == errSecSuccess, let certificate else {
            throw TolaSIGNError.underlying("Could not read the certificate inside the .p12.")
        }

        let commonName = SecCertificateCopySubjectSummary(certificate) as String? ?? "Apple Development"
        let certificateData = SecCertificateCopyData(certificate) as Data
        return P12Inspection(
            certificateCommonName: commonName,
            teamID: extractTeamID(from: commonName),
            certificateData: certificateData,
            identityCount: array.count
        )
    }

    private static func extractTeamID(from commonName: String) -> String? {
        let pattern = #"\(([A-Z0-9]{10})\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(
                in: commonName,
                range: NSRange(commonName.startIndex..., in: commonName)
              ),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: commonName) else {
            return nil
        }
        return String(commonName[range])
    }
}
