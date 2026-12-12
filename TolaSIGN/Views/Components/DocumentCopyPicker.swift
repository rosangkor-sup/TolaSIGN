import SwiftUI
import UIKit
import UniformTypeIdentifiers

extension View {
    func documentCopyPicker(
        isPresented: Binding<Bool>,
        allowsMultipleSelection: Bool = false,
        onSelection: @escaping ([URL]) -> Void
    ) -> some View {
        background {
            DocumentCopyPicker(
                isPresented: isPresented,
                allowsMultipleSelection: allowsMultipleSelection,
                onSelection: onSelection
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    func ipaImportPicker(
        isPresented: Binding<Bool>,
        isImporting: Binding<Bool>,
        onCompletion: @escaping (Result<ImportedApp, Error>) -> Void
    ) -> some View {
        modifier(IPAImportPicker(isPresented: isPresented, isImporting: isImporting, onCompletion: onCompletion))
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
    let isPresented: Binding<Bool>
    let allowsMultipleSelection: Bool
    let onSelection: ([URL]) -> Void

    func makeUIViewController(context: Context) -> Presenter {
        let presenter = Presenter()
        presenter.view.backgroundColor = .clear
        return presenter
    }

    func updateUIViewController(_ presenter: Presenter, context: Context) {
        presenter.presentPicker(
            isPresented: isPresented,
            allowsMultipleSelection: allowsMultipleSelection,
            onSelection: onSelection
        )
    }

    final class Presenter: UIViewController, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
        private var activePicker: UIDocumentPickerViewController?
        private var onResult: (([URL]) -> Void)?

        func presentPicker(
            isPresented: Binding<Bool>,
            allowsMultipleSelection: Bool,
            onSelection: @escaping ([URL]) -> Void
        ) {
            guard isPresented.wrappedValue, activePicker == nil else { return }

            // Present after SwiftUI has finished updating the view hierarchy.
            DispatchQueue.main.async { [weak self] in
                guard let self,
                      isPresented.wrappedValue,
                      activePicker == nil,
                      var host = viewIfLoaded?.window?.rootViewController else { return }
                while let presented = host.presentedViewController {
                    host = presented
                }

                // Providers can assign generic types. Validate filenames after selection.
                let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
                picker.allowsMultipleSelection = allowsMultipleSelection
                picker.shouldShowFileExtensions = true
                picker.delegate = self
                activePicker = picker
                onResult = { urls in
                    isPresented.wrappedValue = false
                    if !urls.isEmpty {
                        onSelection(urls)
                    }
                }
                host.present(picker, animated: true)
                picker.presentationController?.delegate = self
            }
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            finish(controller, with: urls)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            finish(controller, with: [])
        }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            guard let picker = activePicker,
                  presentationController.presentedViewController === picker else { return }
            finish(picker, with: [])
        }

        private func finish(_ picker: UIDocumentPickerViewController, with urls: [URL]) {
            guard activePicker === picker, let onResult else { return }
            self.onResult = nil

            // Capture the URLs now. UIKit may already be dismissing the picker.
            DispatchQueue.main.async {
                let complete = {
                    self.activePicker = nil
                    onResult(urls)
                }
                if picker.isBeingDismissed {
                    if let transition = picker.transitionCoordinator,
                       transition.animate(alongsideTransition: nil, completion: { _ in complete() }) {
                        return
                    }
                } else if picker.presentingViewController != nil {
                    picker.dismiss(animated: true, completion: complete)
                    return
                }
                complete()
            }
        }
    }
}
