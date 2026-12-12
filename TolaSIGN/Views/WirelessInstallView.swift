import SwiftUI
import UniformTypeIdentifiers

struct WirelessInstallView: View {
    let signed: SignedApp

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var ipaAddress = ""
    @State private var manifestAddress = ""
    @State private var manifest: ManifestDocument?
    @State private var showExporter = false
    @State private var showError = false
    @State private var errorMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("1. Export the manifest") {
                    Text("Host the signed IPA on your organization’s trusted HTTPS server. Enter the URL to that IPA.")
                    addressField("Signed IPA HTTPS URL", text: $ipaAddress)
                    Button("Export manifest") { exportManifest() }
                        .disabled(InstallManifest.secureURL(ipaAddress) == nil)
                }
                Section("2. Install") {
                    Text("Upload the exported manifest to your server, then enter its HTTPS URL here. iOS will ask you to confirm.")
                    addressField("Manifest HTTPS URL", text: $manifestAddress)
                    Button("Open iOS installer") { install() }
                        .disabled(InstallManifest.secureURL(manifestAddress) == nil)
                }
            }
            .navigationTitle("Wireless install")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .fileExporter(
                isPresented: $showExporter,
                document: manifest,
                contentType: .propertyList,
                defaultFilename: "\(signed.bundleIdentifier)-manifest"
            ) { result in
                if case .failure(let error) = result {
                    report(error.localizedDescription)
                }
            }
            .alert("Could not continue", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    private func addressField(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }

    private func exportManifest() {
        guard let url = InstallManifest.secureURL(ipaAddress) else { return }
        do {
            manifest = ManifestDocument(data: try InstallManifest.data(for: signed, ipaURL: url))
            showExporter = true
        } catch {
            report(error.localizedDescription)
        }
    }

    private func install() {
        guard let manifestURL = InstallManifest.secureURL(manifestAddress),
              let url = InstallManifest.installationURL(manifestURL: manifestURL) else { return }
        openURL(url) { accepted in
            if !accepted {
                report("iOS could not open this installation link. Check the hosted manifest URL and the provisioning profile.")
            }
        }
    }

    private func report(_ message: String) {
        errorMessage = message
        showError = true
    }
}

private struct ManifestDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.propertyList] }
    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw TolaSIGNError.fileAccess }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
