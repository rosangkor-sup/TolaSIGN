import Foundation

enum AppPaths {
    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var support: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("TolaSIGN", isDirectory: true)
    }

    static var certificates: URL {
        support.appendingPathComponent("Certificates", isDirectory: true)
    }

    static var imports: URL {
        documents.appendingPathComponent("Imported", isDirectory: true)
    }

    static var signed: URL {
        documents.appendingPathComponent("Signed", isDirectory: true)
    }

    static var icons: URL {
        support.appendingPathComponent("Icons", isDirectory: true)
    }

    static var temp: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("TolaSIGN", isDirectory: true)
    }

    static func isTemporaryPickerCopy(_ url: URL) -> Bool {
        let temporaryDirectory = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        let parent = url.resolvingSymlinksInPath().deletingLastPathComponent()
        return parent.pathComponents.starts(with: temporaryDirectory.pathComponents)
    }

    static func discardTemporaryPickerCopy(at url: URL) {
        guard isTemporaryPickerCopy(url) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    static func withCoordinatedRead<T>(at url: URL, _ read: (URL) throws -> T) throws -> T {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }

        var coordinationError: NSError?
        var readResult: Result<T, Error>?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readableURL in
            readResult = Result { try read(readableURL) }
        }
        if let coordinationError {
            throw coordinationError
        }
        guard let readResult else { throw TolaSIGNError.fileAccess }
        return try readResult.get()
    }

    static func prepare() throws {
        let fileManager = FileManager.default
        for directory in [support, certificates, imports, signed, icons, temp] {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }

        var tempURL = temp
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? tempURL.setResourceValues(values)

        var supportURL = support
        values.isExcludedFromBackup = false
        try? supportURL.setResourceValues(values)
    }

    static func clearTemporary() throws {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: temp.path) {
            try fileManager.removeItem(at: temp)
        }
        try fileManager.createDirectory(at: temp, withIntermediateDirectories: true)
    }

    static func directorySize(_ url: URL) -> Int64 {
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true else { continue }
            total += Int64(values.fileSize ?? 0)
        }
        return total
    }

    static func uniqueFileURL(in directory: URL, baseName: String, pathExtension: String) -> URL {
        let cleanBase = baseName.sanitizedFileName
        var candidate = directory.appendingPathComponent("\(cleanBase).\(pathExtension)")
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(cleanBase)-\(counter).\(pathExtension)")
            counter += 1
        }
        return candidate
    }
}

extension String {
    var sanitizedFileName: String {
        let invalid = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let parts = components(separatedBy: invalid)
        let cleaned = parts.joined(separator: "-")
            .replacingOccurrences(of: "..", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "TolaSIGN" : String(cleaned.prefix(120))
    }

    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
