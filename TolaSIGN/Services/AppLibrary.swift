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

    func importIPA(from sourceURL: URL) async throws -> ImportedApp {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        let id = UUID()
        let storedFileName = "\(id.uuidString).ipa"
        let destination = AppPaths.imports.appendingPathComponent(storedFileName)
        let originalFileName = sourceURL.lastPathComponent

        do {
            try await Task.detached(priority: .userInitiated) {
                try FileManager.default.copyItem(at: sourceURL, to: destination)
            }.value
        } catch {
            throw TolaSIGNError.underlying("Could not copy the IPA into TolaSIGN. \(error.localizedDescription)")
        }

        do {
            let info = try await Task.detached(priority: .userInitiated) {
                try IPAInspector.inspect(at: destination)
            }.value

            let iconFileName = saveIcon(info.iconData, id: id)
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
            imported.insert(app, at: 0)
            save()
            return app
        } catch {
            try? fileManager.removeItem(at: destination)
            throw error
        }
    }

    func addSigned(_ app: SignedApp) {
        var signedApp = app
        if let iconFileName = app.iconFileName {
            let source = AppPaths.icons.appendingPathComponent(iconFileName)
            if fileManager.fileExists(atPath: source.path) {
                let newFileName = "\(app.id.uuidString).png"
                let destination = AppPaths.icons.appendingPathComponent(newFileName)
                do {
                    try fileManager.copyItem(at: source, to: destination)
                    signedApp.iconFileName = newFileName
                } catch {
                    // Reuse the original icon reference if the copy fails.
                }
            }
        }
        signed.insert(signedApp, at: 0)
        save()
    }

    func delete(_ app: ImportedApp) {
        try? fileManager.removeItem(at: app.fileURL)
        if let iconURL = app.iconURL {
            try? fileManager.removeItem(at: iconURL)
        }
        imported.removeAll(where: { $0.id == app.id })
        save()
    }

    func delete(_ app: SignedApp) {
        try? fileManager.removeItem(at: app.fileURL)
        if let iconURL = app.iconURL {
            try? fileManager.removeItem(at: iconURL)
        }
        signed.removeAll(where: { $0.id == app.id })
        save()
    }

    func clearTemporaryFiles() {
        try? AppPaths.clearTemporary()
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
            let data = try JSONEncoder().encode(LibraryData(imported: imported, signed: signed))
            try data.write(to: indexURL, options: [.atomic, .completeFileProtection])
        } catch {
            print("TolaSIGN: could not save the library: \(error)")
        }
    }
}
