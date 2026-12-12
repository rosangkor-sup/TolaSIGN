import Foundation
import ZIPFoundation

struct IPAInfo: Sendable {
    let displayName: String
    let bundleIdentifier: String
    let version: String
    let build: String
    let minimumOS: String
    let iconData: Data?
}

struct AppBundleInfo: Sendable {
    let displayName: String
    let bundleIdentifier: String
    let version: String
    let build: String
    let minimumOS: String
    let executable: String
}

enum IPAInspector {
    static func inspect(at url: URL) throws -> IPAInfo {
        let archive: Archive
        do {
            archive = try Archive(url: url, accessMode: .read)
        } catch {
            throw TolaSIGNError.invalidIPA
        }

        guard let infoEntry = archive.first(where: { isMainInfoPlist($0.path) }) else {
            throw TolaSIGNError.missingApp
        }

        let infoData = try extract(infoEntry, from: archive)
        guard let plist = try propertyList(from: infoData) else {
            throw TolaSIGNError.missingInfoPlist
        }

        let bundleIdentifier = string(plist["CFBundleIdentifier"])
        guard !bundleIdentifier.isEmpty else {
            throw TolaSIGNError.missingInfoPlist
        }

        let displayName = bestDisplayName(from: plist)
        let iconData = extractIcon(from: archive, infoPath: infoEntry.path, plist: plist)

        return IPAInfo(
            displayName: displayName,
            bundleIdentifier: bundleIdentifier,
            version: string(plist["CFBundleShortVersionString"]),
            build: string(plist["CFBundleVersion"]),
            minimumOS: string(plist["MinimumOSVersion"]),
            iconData: iconData
        )
    }

    static func appBundleURL(in payload: URL) throws -> URL {
        let contents: [URL]
        do {
            contents = try FileManager.default.contentsOfDirectory(
                at: payload,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            )
        } catch {
            throw TolaSIGNError.missingPayload
        }

        let apps = contents.filter { $0.pathExtension.lowercased() == "app" }
        guard let app = apps.first else { throw TolaSIGNError.missingApp }
        guard apps.count == 1 else {
            throw TolaSIGNError.underlying("The IPA must contain one main app in Payload.")
        }
        return app
    }

    static func packageSignedPayload(
        at payload: URL, appName: String, executable: String, to destination: URL, compress: Bool
    ) throws {
        try FileManager.default.zipItem(
            at: payload, to: destination, shouldKeepParent: true,
            compressionMethod: compress ? .deflate : .none
        )
        let archive = try Archive(url: destination, accessMode: .read)
        let path = "Payload/\(appName)"
        guard archive["\(path)/embedded.mobileprovision"] != nil,
              archive["\(path)/_CodeSignature/CodeResources"] != nil,
              archive["\(path)/\(executable)"] != nil else {
            throw TolaSIGNError.invalidIPA
        }
    }

    private static func isMainInfoPlist(_ path: String) -> Bool {
        let parts = path.split(separator: "/", omittingEmptySubsequences: true)
        return parts.count == 3
            && parts[0] == "Payload"
            && parts[1].hasSuffix(".app")
            && parts[2] == "Info.plist"
    }

    private static func extract(_ entry: Entry, from archive: Archive) throws -> Data {
        var data = Data()
        _ = try archive.extract(entry, consumer: { chunk in
            data.append(chunk)
        })
        return data
    }

    private static func propertyList(from data: Data) throws -> [String: Any]? {
        let object = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        return object as? [String: Any]
    }

    private static func string(_ value: Any?) -> String {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return ""
    }

    private static func bestDisplayName(from plist: [String: Any]) -> String {
        let candidates = [
            string(plist["CFBundleDisplayName"]),
            string(plist["CFBundleName"])
        ]
        return candidates.first(where: { !$0.trimmed.isEmpty }) ?? "Untitled App"
    }

    private static func extractIcon(from archive: Archive, infoPath: String, plist: [String: Any]) -> Data? {
        let appPath = (infoPath as NSString).deletingLastPathComponent
        var names: [String] = []

        if let icons = plist["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String] {
            names.append(contentsOf: files)
        }

        if let icons = plist["CFBundleIcons~ipad"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String] {
            names.append(contentsOf: files)
        }

        if let iconFile = plist["CFBundleIconFile"] as? String {
            names.append(iconFile)
        }

        var bestEntry: Entry?
        for name in Set(names) {
            let base = name.hasSuffix(".png") ? String(name.dropLast(4)) : name
            for suffix in ["@3x.png", "@2x.png", ".png"] {
                let path = "\(appPath)/\(base)\(suffix)"
                guard let entry = archive.first(where: { $0.path == path }),
                      entry.uncompressedSize > 0,
                      entry.uncompressedSize <= 12_000_000 else { continue }
                if bestEntry == nil || entry.uncompressedSize > bestEntry!.uncompressedSize {
                    bestEntry = entry
                }
            }
        }

        if bestEntry == nil {
            for entry in archive {
                guard entry.path.hasPrefix(appPath + "/"),
                      entry.path.hasSuffix(".png"),
                      entry.uncompressedSize > 0,
                      entry.uncompressedSize <= 12_000_000 else { continue }
                let filename = (entry.path as NSString).lastPathComponent.lowercased()
                guard filename.contains("appicon") || filename.hasPrefix("icon") else { continue }
                if bestEntry == nil || entry.uncompressedSize > bestEntry!.uncompressedSize {
                    bestEntry = entry
                }
            }
        }

        guard let bestEntry else { return nil }
        return try? extract(bestEntry, from: archive)
    }
}

enum AppBundleReader {
    static func read(at appURL: URL) throws -> AppBundleInfo {
        let infoURL = appURL.appendingPathComponent("Info.plist")
        guard let data = try? Data(contentsOf: infoURL) else {
            throw TolaSIGNError.missingInfoPlist
        }
        let object = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        guard let plist = object as? [String: Any] else {
            throw TolaSIGNError.missingInfoPlist
        }

        let bundleIdentifier = string(plist["CFBundleIdentifier"])
        guard !bundleIdentifier.isEmpty else {
            throw TolaSIGNError.missingInfoPlist
        }

        let displayCandidates = [
            string(plist["CFBundleDisplayName"]),
            string(plist["CFBundleName"])
        ]
        let displayName = displayCandidates.first(where: { !$0.trimmed.isEmpty })
            ?? appURL.deletingPathExtension().lastPathComponent

        let executable = string(plist["CFBundleExecutable"])
        guard !executable.isEmpty,
              executable != ".", executable != "..", !executable.contains("/") else {
            throw TolaSIGNError.missingInfoPlist
        }

        return AppBundleInfo(
            displayName: displayName,
            bundleIdentifier: bundleIdentifier,
            version: string(plist["CFBundleShortVersionString"]),
            build: string(plist["CFBundleVersion"]),
            minimumOS: string(plist["MinimumOSVersion"]),
            executable: executable
        )
    }

    private static func string(_ value: Any?) -> String {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return ""
    }
}
