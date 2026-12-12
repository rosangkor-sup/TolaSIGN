import SwiftUI
import UIKit
import UniformTypeIdentifiers

extension View {
    func documentCopyPicker(isPresented: Binding<Bool>, onSelection: @escaping ([URL]) -> Void) -> some View {
        modifier(DocumentCopyPickerSheet(isPresented: isPresented, onSelection: onSelection))
    }

    func ipaImportPicker(
        isPresented: Binding<Bool>,
        isImporting: Binding<Bool>,
        onCompletion: @escaping (Result<ImportedApp, Error>) -> Void
    ) -> some View {
        modifier(IPAImportPicker(isPresented: isPresented, isImporting: isImporting, onCompletion: onCompletion))
    }
}

private struct DocumentCopyPickerSheet: ViewModifier {
    @Binding var isPresented: Bool
    let onSelection: ([URL]) -> Void
    @State private var selection: [URL] = []

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: finish) {
            DocumentCopyPicker { urls in
                selection = urls
                isPresented = false
            }
            .ignoresSafeArea()
        }
    }

    private func finish() {
        let urls = selection
        selection = []
        if !urls.isEmpty {
            onSelection(urls)
        }
    }
}

private struct IPAImportPicker: ViewModifier {
    @EnvironmentObject private var library: AppLibrary
    @Binding var isPresented: Bool
    @Binding var isImporting: Bool
    let onCompletion: (Result<ImportedApp, Error>) -> Void

    func body(content: Content) -> some View {
        content.documentCopyPicker(isPresented: $isPresented) { urls in
            guard urls.count == 1, let url = urls.first else {
                urls.forEach { AppPaths.discardTemporaryPickerCopy(at: $0) }
                onCompletion(.failure(TolaSIGNError.underlying("Select one .ipa file at a time.")))
                return
            }
            guard !isImporting else {
                AppPaths.discardTemporaryPickerCopy(at: url)
                return
            }

            isImporting = true
            Task {
                let result: Result<ImportedApp, Error>
                do {
                    result = .success(try await library.importIPA(from: url, isPickerCopy: true))
                } catch {
                    result = .failure(error)
                }
                isImporting = false
                onCompletion(result)
            }
        }
    }
}

private struct DocumentCopyPicker: UIViewControllerRepresentable {
    let onSelection: ([URL]) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        // Providers can assign generic types. Validate each filename after selection.
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = true
        picker.shouldShowFileExtensions = true
        return picker
    }

    func updateUIViewController(_ picker: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelection: onSelection)
    }

    @MainActor
    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onSelection: ([URL]) -> Void

        init(onSelection: @escaping ([URL]) -> Void) {
            self.onSelection = onSelection
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onSelection(urls)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onSelection([])
        }
    }
}
