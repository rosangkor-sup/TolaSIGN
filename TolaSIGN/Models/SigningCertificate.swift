import Foundation

enum CertificateValidity: String, Codable, Sendable {
    case valid
    case expiringSoon
    case expired

    var label: String {
        switch self {
        case .valid: return "Valid"
        case .expiringSoon: return "Expiring soon"
        case .expired: return "Expired"
        }
    }
}

struct SigningCertificate: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var displayName: String
    var certificateCommonName: String
    var teamID: String
    var profileName: String
    var applicationIdentifier: String
    var bundleIdentifier: String
    var isWildcard: Bool
    var provisionsAllDevices: Bool
    var getTaskAllow: Bool
    var deviceCount: Int
    var profileExpiration: Date
    var createdAt: Date
    var p12FileName: String
    var profileFileName: String

    var isExpired: Bool {
        profileExpiration <= Date()
    }

    var daysRemaining: Int {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        let end = calendar.startOfDay(for: profileExpiration)
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    var validity: CertificateValidity {
        if isExpired { return .expired }
        if daysRemaining <= 7 { return .expiringSoon }
        return .valid
    }

    var installType: String {
        if provisionsAllDevices { return "Enterprise / in-house" }
        if getTaskAllow { return "Development" }
        return "Ad Hoc / Distribution"
    }

    var profileSummary: String {
        let scope = isWildcard ? "Wildcard App ID" : bundleIdentifier
        return "\(scope) · \(deviceCount == 0 ? "No device list" : "\(deviceCount) devices")"
    }

    var daysRemainingText: String {
        if isExpired { return "Expired" }
        if daysRemaining == 0 { return "Expires today" }
        if daysRemaining == 1 { return "1 day left" }
        return "\(daysRemaining) days left"
    }

    func supports(bundleIdentifier identifier: String) -> Bool {
        guard isWildcard else {
            return identifier == bundleIdentifier
        }
        let escaped = NSRegularExpression.escapedPattern(for: bundleIdentifier)
        let pattern = "^" + escaped.replacingOccurrences(of: "\\*", with: ".*") + "$"
        return identifier.range(of: pattern, options: .regularExpression) != nil
    }
}

struct CertificateSecret: Sendable {
    let p12URL: URL
    let profileURL: URL
    let password: String
}
