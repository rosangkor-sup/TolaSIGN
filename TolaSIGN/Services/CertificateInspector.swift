import Foundation
import OpenSSL
import Security

struct P12Inspection: Sendable {
    let certificateCommonName: String
    let teamID: String?
    let certificateData: Data
}

enum CertificateInspector {
    private static let openSSLProviders: Void = {
        // Loading a provider explicitly disables implicit loading of the default provider.
        _ = OSSL_PROVIDER_load(nil, "default")
        _ = OSSL_PROVIDER_load(nil, "legacy")
    }()

    static func inspect(p12Data: Data, password: String) throws -> P12Inspection {
        guard !password.utf8.contains(0) else { throw TolaSIGNError.invalidPassword }

        var items: CFArray?
        let options = [kSecImportExportPassphrase as String: password] as CFDictionary
        let status = SecPKCS12Import(p12Data as CFData, options, &items)

        if status == errSecSuccess,
           let array = items as? [[String: Any]],
           let identityValue = array.first?[kSecImportItemIdentity as String] {
            // SecPKCS12Import stores a SecIdentity at this key. Core Foundation
            // references cannot be conditionally downcast in Swift.
            let identity = identityValue as! SecIdentity
            var certificate: SecCertificate?
            if SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess, let certificate {
                return inspection(for: certificate, data: SecCertificateCopyData(certificate) as Data)
            }
        }

        return try inspectWithOpenSSL(p12Data: p12Data, password: password)
    }

    private static func inspectWithOpenSSL(p12Data: Data, password: String) throws -> P12Inspection {
        _ = openSSLProviders
        ERR_clear_error()
        defer { ERR_clear_error() }

        let container = p12Data.withUnsafeBytes { buffer -> OpaquePointer? in
            var input = buffer.bindMemory(to: UInt8.self).baseAddress
            guard input != nil else { return nil }
            return d2i_PKCS12(nil, &input, buffer.count)
        }
        guard let container else { throw TolaSIGNError.invalidP12 }
        defer { PKCS12_free(container) }

        var privateKey: OpaquePointer?
        var certificate: OpaquePointer?
        defer {
            EVP_PKEY_free(privateKey)
            X509_free(certificate)
        }

        let parsed = password.withCString { passphrase in
            PKCS12_parse(container, passphrase, &privateKey, &certificate, nil)
        }
        guard parsed == 1 else {
            let error = ERR_peek_last_error()
            if ERR_GET_LIB(error) == ERR_LIB_PKCS12 && ERR_GET_REASON(error) == PKCS12_R_MAC_VERIFY_FAILURE {
                throw TolaSIGNError.invalidPassword
            }
            throw TolaSIGNError.invalidP12
        }
        guard privateKey != nil, let certificate else { throw TolaSIGNError.missingP12Identity }

        let length = i2d_X509(certificate, nil)
        guard length > 0 else { throw TolaSIGNError.invalidP12 }
        var certificateData = Data(count: Int(length))
        let written = certificateData.withUnsafeMutableBytes { buffer in
            var output = buffer.bindMemory(to: UInt8.self).baseAddress
            return i2d_X509(certificate, &output)
        }
        guard written == length,
              let appleCertificate = SecCertificateCreateWithData(nil, certificateData as CFData) else {
            throw TolaSIGNError.invalidP12
        }
        return inspection(for: appleCertificate, data: certificateData)
    }

    private static func inspection(for certificate: SecCertificate, data: Data) -> P12Inspection {
        let commonName = SecCertificateCopySubjectSummary(certificate) as String? ?? "Apple Development"
        return P12Inspection(
            certificateCommonName: commonName,
            teamID: extractTeamID(from: commonName),
            certificateData: data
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
