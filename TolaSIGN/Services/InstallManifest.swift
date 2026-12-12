import Foundation

enum InstallManifest {
    static func secureURL(_ text: String) -> URL? {
        guard let components = URLComponents(string: text.trimmed),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              components.fragment == nil else { return nil }
        return components.url
    }

    static func data(for app: SignedApp, ipaURL: URL) throws -> Data {
        let item: [String: Any] = [
            "assets": [["kind": "software-package", "url": ipaURL.absoluteString]],
            "metadata": [
                "bundle-identifier": app.bundleIdentifier,
                "bundle-version": app.build.isEmpty ? app.version : app.build,
                "kind": "software",
                "title": app.displayName
            ]
        ]
        return try PropertyListSerialization.data(fromPropertyList: ["items": [item]], format: .xml, options: 0)
    }

    static func installationURL(manifestURL: URL) -> URL? {
        var components = URLComponents()
        components.scheme = "itms-services"
        components.host = ""
        components.queryItems = [
            URLQueryItem(name: "action", value: "download-manifest"),
            URLQueryItem(name: "url", value: manifestURL.absoluteString)
        ]
        // A nested URL can contain literal plus signs, which some query parsers read as spaces.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url
    }
}
