import Foundation
import ZIPFoundation

@main
struct WorkflowSmokeTest {
    static func main() throws {
        let input = URL(fileURLWithPath: CommandLine.arguments[1])
        let workspace = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
        let imported = try IPAInspector.inspect(at: input)
        precondition(imported.bundleIdentifier == "com.tola.tolasign")

        let extracted = workspace.appendingPathComponent("Fixture", isDirectory: true)
        try FileManager.default.unzipItem(at: input, to: extracted)
        let payload = extracted.appendingPathComponent("Payload", isDirectory: true)
        let app = try IPAInspector.appBundleURL(in: payload)
        let info = try AppBundleReader.read(at: app)
        let signature = app.appendingPathComponent("_CodeSignature", isDirectory: true)
        try FileManager.default.createDirectory(at: signature, withIntermediateDirectories: true)
        // These fixtures test archive structure. They are not installable signing assets.
        try Data("test profile".utf8).write(to: app.appendingPathComponent("embedded.mobileprovision"))
        try Data("test resources".utf8).write(to: signature.appendingPathComponent("CodeResources"))
        try Data("exclude this".utf8).write(to: extracted.appendingPathComponent("OutsidePayload"))

        for compress in [false, true] {
            let output = workspace.appendingPathComponent("test-\(compress).ipa")
            try IPAInspector.packageSignedPayload(
                at: payload, appName: app.lastPathComponent, executable: info.executable,
                to: output, compress: compress
            )
            let archive = try Archive(url: output, accessMode: .read)
            precondition(archive.allSatisfy { $0.path.hasPrefix("Payload/") })
            let packaged = try IPAInspector.inspect(at: output)
            precondition(packaged.bundleIdentifier == imported.bundleIdentifier)
        }

        let signed = SignedApp(
            id: UUID(), fileName: "signed.ipa", displayName: "TolaSIGN & Test",
            bundleIdentifier: info.bundleIdentifier, version: info.version, build: info.build,
            size: 10, signedAt: Date(), certificateName: "Test", iconFileName: nil
        )
        let manifest = try InstallManifest.data(
            for: signed, ipaURL: URL(string: "https://example.test/build.ipa")!
        )
        let plist = try PropertyListSerialization.propertyList(from: manifest, options: [], format: nil)
        let items = (plist as? [String: [[String: Any]]])?["items"]
        precondition((items?.first?["metadata"] as? [String: String])?["title"] == signed.displayName)
        let hosted = InstallManifest.secureURL("https://example.test/manifest.plist?v=a+b&n=2")!
        let launch = InstallManifest.installationURL(manifestURL: hosted)!
        precondition(launch.scheme == "itms-services")
        precondition(URLComponents(url: launch, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "url" })?.value == hosted.absoluteString)
        precondition(InstallManifest.secureURL("http://example.test/manifest.plist") == nil)
        precondition(InstallManifest.secureURL("https://a:b@example.test/manifest.plist") == nil)

        let stored = try JSONEncoder().encode(signed)
        let decoded = try JSONDecoder().decode(SignedApp.self, from: stored)
        precondition(decoded == signed && decoded.signingRequest == nil)
        var options = SigningOptions(customBundleIdentifier: "  \(info.bundleIdentifier)  ")
        precondition(options.normalized.customBundleIdentifier == info.bundleIdentifier)
        options.compressOutput = true
        precondition(options.normalized.compressOutput)
        print("IPA inspection, both packaging modes, library compatibility, and HTTPS manifest passed.")
    }
}
