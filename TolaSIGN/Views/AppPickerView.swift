import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct AppPickerView: View {
    @EnvironmentObject private var library: AppLibrary
    @EnvironmentObject private var certificates: CertificateStore
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss

    @State private var selectedApp: ImportedApp?
    @State private var showImporter = false
    @State private var isImporting = false
    @State private var errorMessage: String?
    @State private var showError = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                if library.imported.isEmpty {
                    EmptyStateView(
                        icon: "square.and.arrow.down",
                        title: "No IPAs yet",
                        message: "Import an .ipa file to sign it with your certificate.",
                        actionTitle: "Import IPA"
                    ) {
                        showImporter = true
                    }
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 11) {
                            ForEach(library.imported) { app in
                                Button {
                                    Haptics.tap()
                                    selectedApp = app
                                } label: {
                                    AppRow(
                                        iconURL: app.iconURL,
                                        title: app.displayName,
                                        subtitle: app.bundleIdentifier,
                                        sizeText: app.size.formattedBytes,
                                        dateText: app.importedAt.shortDay
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(20)
                    }
                }

                if isImporting {
                    ProgressView("Importing IPA…")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Theme.backgroundLift)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Theme.stroke, lineWidth: 1)
                        )
                }
            }
            .navigationTitle("Choose an IPA")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showImporter = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.item],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
            .alert("Could not import IPA", isPresented: $showError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "Unknown error")
            }
            .sheet(item: $selectedApp) { app in
                SignFlowView(app: app)
                    .environmentObject(library)
                    .environmentObject(certificates)
                    .environmentObject(router)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            guard url.pathExtension.lowercased() == "ipa" else {
                errorMessage = "Choose a .ipa file, not a .\(url.pathExtension) file."
                showError = true
                return
            }
            isImporting = true
            Task {
                do {
                    let app = try await library.importIPA(from: url)
                    isImporting = false
                    selectedApp = app
                    Haptics.success()
                } catch {
                    isImporting = false
                    errorMessage = error.localizedDescription
                    showError = true
                    Haptics.error()
                }
            }
        case .failure(let error):
            if (error as NSError).code == NSUserCancelledError {
                return
            }
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
