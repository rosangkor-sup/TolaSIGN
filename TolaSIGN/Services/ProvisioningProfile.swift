import Foundation

struct ProvisioningProfile {
    let name: String
    let appIDName: String
    let teamID: String
    let applicationIdentifier: String
    let expirationDate: Date
    let creationDate: Date?
    let provisionedDevices: [String]
    let developerCertificates: [Data]
    let entitlements: [String: Any]
    let provisionsAllDevices: Bool
    let getTaskAllow: Bool

    var bundleIdentifier: String {
        let prefix = teamID + "."
        if !teamID.isEmpty, applicationIdentifier.hasPrefix(prefix) {
            return String(applicationIdentifier.dropFirst(prefix.count))
        }
        if let dot = applicationIdentifier.firstIndex(of: ".") {
            return String(applicationIdentifier[applicationIdentifier.index(after: dot)...])
        }
        return applicationIdentifier
    }

    var isWildcard: Bool {
        bundleIdentifier.contains("*")
    }

    var isEnterprise: Bool {
        provisionsAllDevices
    }

    var isDevelopment: Bool {
        getTaskAllow
    }

    var deviceCount: Int {
        provisionedDevices.count
    }

    func supports(bundleIdentifier identifier: String) -> Bool {
        guard !isWildcard else {
            let escaped = NSRegularExpression.escapedPattern(for: bundleIdentifier)
            let pattern = "^" + escaped.replacingOccurrences(of: "\\*", with: ".*") + "$"
            return identifier.range(of: pattern, options: .regularExpression) != nil
        }
        return identifier == bundleIdentifier
    }

    static func parse(data: Data) throws -> ProvisioningProfile {
        guard let xmlStart = data.range(of: Data("<?xml".utf8)),
              let xmlEnd = data.range(of: Data("</plist>".utf8)),
              xmlStart.lowerBound < xmlEnd.upperBound else {
            throw TolaSIGNError.invalidProfile
        }

        let plistData = data.subdata(in: xmlStart.lowerBound..<xmlEnd.upperBound)
        var format = PropertyListSerialization.PropertyListFormat.xml
        let object: Any
        do {
            object = try PropertyListSerialization.propertyList(
                from: plistData,
                options: [],
                format: &format
            )
        } catch {
            throw TolaSIGNError.invalidProfile
        }

        guard let dictionary = object as? [String: Any],
              let name = dictionary["Name"] as? String,
              let expiration = dictionary["ExpirationDate"] as? Date else {
            throw TolaSIGNError.invalidProfile
        }

        if let platforms = dictionary["Platform"] as? [String],
           !platforms.isEmpty,
           !platforms.contains("iOS") {
            throw TolaSIGNError.invalidProfile
        }

        let teamIDs = dictionary["TeamIdentifier"] as? [String] ?? []
        let entitlements = dictionary["Entitlements"] as? [String: Any] ?? [:]
        let appIdentifier = entitlements["application-identifier"] as? String
            ?? entitlements["com.apple.application-identifier"] as? String
            ?? ""

        var teamID = teamIDs.first ?? ""
        if teamID.isEmpty, let dot = appIdentifier.firstIndex(of: ".") {
            teamID = String(appIdentifier[..<dot])
        }

        let developerCertificates = dictionary["DeveloperCertificates"] as? [Data] ?? []
        let devices = dictionary["ProvisionedDevices"] as? [String] ?? []
        let provisionsAllDevices = dictionary["ProvisionsAllDevices"] as? Bool ?? false
        let getTaskAllow = entitlements["get-task-allow"] as? Bool ?? false
        let appIDName = dictionary["AppIDName"] as? String ?? name
        let creationDate = dictionary["CreationDate"] as? Date

        guard !appIdentifier.isEmpty else {
            throw TolaSIGNError.invalidProfile
        }

        return ProvisioningProfile(
            name: name,
            appIDName: appIDName,
            teamID: teamID,
            applicationIdentifier: appIdentifier,
            expirationDate: expiration,
            creationDate: creationDate,
            provisionedDevices: devices,
            developerCertificates: developerCertificates,
            entitlements: entitlements,
            provisionsAllDevices: provisionsAllDevices,
            getTaskAllow: getTaskAllow
        )
    }
}
