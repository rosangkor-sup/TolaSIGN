import Combine
import Foundation

@MainActor
final class AppLibrary: ObservableObject {
    @Published private(set) var imported: [ImportedApp] = []
    @Published private(set) var signed: [SignedApp] = []

    private let fileManager = FileManager.default
    private var indexURL: URL {
        AppPaths.support.appendingPathComponent("library.json")
    }

    init() {
        do {
            try AppPaths.prepare()
        } catch {
            print("TolaSIGN: could not prepare app folders: \(error)")
        }
        load()
    }

    var totalStorageBytes: Int64 {
        AppPaths.directorySize(AppPaths.imports)
            + AppPaths.directorySize(AppPaths.signed)
            + AppPaths.directorySize(AppPaths.certificates)
    }

    func importIPA(from sourceURL: URL, isPickerCopy: Bool = false) async throws -> ImportedApp {
        let id = UUID()
        let storedFileName = "\(id.uuidString).ipa"
        let destination = AppPaths.imports.appendingPathComponent(storedFileName)
        let originalFileName = sourceURL.lastPathComponent
        var iconFileName: String?

        do {
            let info = try await Task.detached(priority: .userInitiated) {
                let movePickerCopy = isPickerCopy && AppPaths.isTemporaryPickerCopy(sourceURL)
                defer {
                    if movePickerCopy {
                        AppPaths.discardTemporaryPickerCopy(at: sourceURL)
                    }
                }

                guard sourceURL.pathExtension.lowercased() == "ipa" else {
                    throw TolaSIGNError.underlying("Choose a file ending in .ipa.")
                }

                do {
                    if movePickerCopy {
                        try FileManager.default.moveItem(at: sourceURL, to: destination)
                    } else {
                        try AppPaths.withCoordinatedRead(at: sourceURL) { readableURL in
                            try FileManager.default.copyItem(at: readableURL, to: destination)
                        }
                    }
                } catch {
                    throw TolaSIGNError.underlying("Could not save the IPA in TolaSIGN. \(error.localizedDescription)")
                }

                return try IPAInspector.inspect(at: destination)
            }.value

            iconFileName = saveIcon(info.iconData, id: id)
            let size = fileSize(at: destination)
            let app = ImportedApp(
                id: id,
                originalFileName: originalFileName,
                storedFileName: storedFileName,
                displayName: info.displayName,
                bundleIdentifier: info.bundleIdentifier,
                version: info.version,
                build: info.build,
                minimumOS: info.minimumOS,
                size: size,
                importedAt: Date(),
                iconFileName: iconFileName
            )
            let updatedImports = [app] + imported
            try writeIndex(imported: updatedImports, signed: signed)
            imported = updatedImports
            return app
        } catch {
            try? fileManager.removeItem(at: destination)
            if let iconFileName {
                try? fileManager.removeItem(at: AppPaths.icons.appendingPathComponent(iconFileName))
            }
            throw error
        }
    }

    func signedApp(for request: SigningRequest) -> SignedApp? {
        signed.first { app in
            app.signingRequest == request && app.size > 0 && fileSize(at: app.fileURL) == app.size
        }
    }

    func addSigned(_ app: SignedApp) throws {
        let updatedSigned = [app] + signed
        try writeIndex(imported: imported, signed: updatedSigned)
        signed = updatedSigned
    }

    func delete(_ app: ImportedApp) {
        try? fileManager.removeItem(at: app.fileURL)
        imported.removeAll(where: { $0.id == app.id })
        deleteUnusedIcon(app.iconFileName)
        save()
    }

    func delete(_ app: SignedApp) {
        try? fileManager.removeItem(at: app.fileURL)
        signed.removeAll(where: { $0.id == app.id })
        deleteUnusedIcon(app.iconFileName)
        save()
    }

    func clearTemporaryFiles() {
        try? AppPaths.clearTemporary()
    }

    private func deleteUnusedIcon(_ fileName: String?) {
        guard let fileName,
              !imported.contains(where: { $0.iconFileName == fileName }),
              !signed.contains(where: { $0.iconFileName == fileName }) else { return }
        try? fileManager.removeItem(at: AppPaths.icons.appendingPathComponent(fileName))
    }

    private func saveIcon(_ data: Data?, id: UUID) -> String? {
        guard let data, !data.isEmpty else { return nil }
        let fileName = "\(id.uuidString).png"
        let url = AppPaths.icons.appendingPathComponent(fileName)
        do {
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            return fileName
        } catch {
            return nil
        }
    }

    private func fileSize(at url: URL) -> Int64 {
        guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              let number = attributes[.size] as? NSNumber else {
            return 0
        }
        return number.int64Value
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode(LibraryData.self, from: data) else {
            return
        }

        imported = decoded.imported.filter { fileManager.fileExists(atPath: $0.fileURL.path) }
        signed = decoded.signed.filter { fileManager.fileExists(atPath: $0.fileURL.path) }
    }

    private func save() {
        do {
            try writeIndex(imported: imported, signed: signed)
        } catch {
            print("TolaSIGN: could not save the library: \(error)")
        }
    }

    private func writeIndex(imported: [ImportedApp], signed: [SignedApp]) throws {
        let data = try JSONEncoder().encode(LibraryData(imported: imported, signed: signed))
        try data.write(to: indexURL, options: [.atomic, .completeFileProtection])
    }
}
