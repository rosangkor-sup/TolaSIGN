import Foundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct CertificateImportView: View {
    var initialFile: PendingCredentialFile? = nil

    @EnvironmentObject private var certificates: CertificateStore
    @Environment(\.dismiss) private var dismiss

    @State private var p12: PendingCredentialFile?
    @State private var profile: PendingCredentialFile?
    @State private var certificateName: String?
    @State private var didLoadInitialFile = false
    @State private var password = ""
    @State private var displayName = ""
    @State private var showPassword = false
    @State private var showPicker = false
    @State private var pickedURLs: [URL] = []
    @State private var isReading = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var showError = false

    private var canSave: Bool {
        p12 != nil && profile != nil && !isReading && !isSaving
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header

                        if isReading {
                            ProgressView("Reading selected files…")
                                .foregroundStyle(Theme.textSecondary)
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 13) {
                                sectionLabel("1", "Certificate", "The .p12 exported from Keychain Access or your signing service.")
                                FilePickRow(
                                    icon: "key.horizontal.fill",
                                    title: "Private key",
                                    subtitle: "Choose a .p12 or .pfx file",
                                    fileName: p12?.fileName,
                                    action: openPicker
                                )
                                .disabled(isReading)
                            }
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 13) {
                                sectionLabel("2", "Provisioning profile", "The .mobileprovision that includes this iPhone and the certificate.")
                                FilePickRow(
                                    icon: "doc.badge.gearshape",
                                    title: "Profile",
                                    subtitle: "Choose a .mobileprovision or .provisionprofile file",
                                    fileName: profile?.fileName,
                                    action: openPicker
                                )
                                .disabled(isReading)
                            }
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 13) {
                                sectionLabel("3", "Public certificate (optional)", "A .cer or .crt contains only the public certificate. Signing still requires the .p12 with its private key.")
                                FilePickRow(
                                    icon: "checkmark.seal",
                                    title: "Certificate",
                                    subtitle: "Choose a .cer, .crt, or .der file",
                                    fileName: certificateName,
                                    action: openPicker
                                )
                                .disabled(isReading)

                                if certificateName != nil && (p12 == nil || profile == nil) {
                                    Text("This is the public half only. To sign, also import the .p12 that contains the private key and the matching .mobileprovision.")
                                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                        .foregroundStyle(Theme.warning)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }

                        GlassCard {
                            VStack(alignment: .leading, spacing: 13) {
                                sectionLabel("4", "Unlock the key", "TolaSIGN stores the password in Keychain, never in the project file.")

                                HStack(spacing: 10) {
                                    Group {
                                        if showPassword {
                                            TextField("Certificate password", text: $password)
                                        } else {
                                            SecureField("Certificate password", text: $password)
                                        }
                                    }
                                    .textContentType(.password)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.system(size: 14, weight: .medium, design: .rounded))
                                    .foregroundStyle(Theme.textPrimary)
                                    .padding(13)
                                    .background(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .fill(Theme.surface)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .strokeBorder(Theme.stroke, lineWidth: 1)
                                    )

                                    Button {
                                        showPassword.toggle()
                                    } label: {
                                        Image(systemName: showPassword ? "eye.slash" : "eye")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundStyle(Theme.textSecondary)
                                            .frame(width: 42, height: 42)
                                            .background(
                                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                    .fill(Theme.surface)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }

                                TextField("Display name (optional)", text: $displayName)
                                    .textInputAutocapitalization(.words)
                                    .autocorrectionDisabled()
                                    .font(.system(size: 14, weight: .medium, design: .rounded))
                                    .foregroundStyle(Theme.textPrimary)
                                    .padding(13)
                                    .background(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .fill(Theme.surface)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .strokeBorder(Theme.stroke, lineWidth: 1)
                                    )
                            }
                        }

                        if let errorMessage {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(Theme.danger)
                                Text(errorMessage)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(Theme.danger)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(13)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Theme.danger.opacity(0.09))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Theme.danger.opacity(0.20), lineWidth: 1)
                            )
                        }

                        Button {
                            save()
                        } label: {
                            HStack(spacing: 8) {
                                if isSaving {
                                    ProgressView()
                                        .tint(Color.black.opacity(0.75))
                                }
                                Text(isSaving ? "Checking…" : "Add certificate")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle(enabled: canSave))
                        .disabled(!canSave)

                        HStack(spacing: 7) {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 10, weight: .semibold))
                            Text("Your certificate, profile, and password never leave this iPhone.")
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        }
                        .foregroundStyle(Theme.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.bottom, 8)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Add certificate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .disabled(isSaving)
                }
            }
            .sheet(isPresented: $showPicker, onDismiss: importPickedFiles) {
                CredentialDocumentPicker { urls in
                    pickedURLs = urls
                    showPicker = false
                }
                .ignoresSafeArea()
            }
            .alert("Could not import certificate", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
            .interactiveDismissDisabled(isSaving)
            .onAppear(perform: loadInitialFile)
        }
    }

    private func loadInitialFile() {
        guard !didLoadInitialFile, let initialFile else { return }
        didLoadInitialFile = true
        apply(initialFile)
    }

    private func apply(_ file: PendingCredentialFile) {
        switch file.kind {
        case .p12:
            p12 = file
        case .provision:
            profile = file
        case .certificate:
            certificateName = file.fileName
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 13) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.10))
                    .frame(width: 48, height: 48)
                Image(systemName: "person.badge.key.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Bring your own identity")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text("Select your .p12 and matching profile in Files, then tap Open. You can add both files at once.")
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func sectionLabel(_ number: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.accent)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Theme.accent.opacity(0.12)))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text(detail)
                    .font(.system(size: 11, weight: .regular, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func openPicker() {
        showPicker = true
    }

    private func importPickedFiles() {
        let urls = pickedURLs
        guard !urls.isEmpty else { return }
        pickedURLs = []
        isReading = true
        errorMessage = nil

        Task {
            defer { isReading = false }
            var importedKinds: Set<PendingCredentialFile.Kind> = []
            var failures: [String] = []
            for url in urls {
                do {
                    let file = try await PendingCredentialFile.read(from: url, isPickerCopy: true)
                    guard importedKinds.insert(file.kind).inserted else {
                        failures.append("Choose one file of each type. Skipped \(file.fileName).")
                        continue
                    }
                    apply(file)
                } catch {
                    failures.append("\(url.lastPathComponent) — \(error.localizedDescription)")
                }
            }
            if !failures.isEmpty {
                errorMessage = failures.joined(separator: "\n")
                showError = true
            }
        }
    }

    private func save() {
        guard canSave, let p12, let profile else { return }
        isSaving = true
        errorMessage = nil

        do {
            _ = try certificates.importCertificate(
                p12Data: p12.data,
                profileData: profile.data,
                password: password,
                displayName: displayName
            )
            isSaving = false
            Haptics.success()
            dismiss()
        } catch {
            isSaving = false
            errorMessage = error.localizedDescription
            showError = true
            Haptics.error()
        }
    }
}

private struct CredentialDocumentPicker: UIViewControllerRepresentable {
    let onSelection: ([URL]) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        // Providers can give credential files generic types. Classify them by filename after selection.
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

private struct FilePickRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let fileName: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.accent.opacity(0.09)))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text(fileName ?? subtitle)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(fileName == nil ? Theme.textSecondary : Theme.accent)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: fileName == nil ? "plus.circle" : "checkmark.circle.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(fileName == nil ? Theme.textSecondary : Theme.accent)
            }
            .padding(13)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
