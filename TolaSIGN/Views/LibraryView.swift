import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject private var library: AppLibrary
    @EnvironmentObject private var certificates: CertificateStore
    @EnvironmentObject private var router: AppRouter

    @State private var tab = 0
    @State private var activeSheet: LibrarySheet?
    @State private var showImporter = false
    @State private var isImporting = false
    @State private var alert: LibraryAlert?

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        segmentedControl
                        content
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 30)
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
            .navigationBarHidden(true)
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.item],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .sign(let app):
                    SignFlowView(app: app)
                        .environmentObject(library)
                        .environmentObject(certificates)
                        .environmentObject(router)
                case .signed(let app):
                    SignedAppDetailView(app: app)
                        .environmentObject(library)
                case .share(let url):
                    ActivityView(items: [url])
                }
            }
            .alert(item: $alert) { item in
                switch item {
                case .delete(let target):
                    return Alert(
                        title: Text("Delete this item?"),
                        message: Text("This removes the file from TolaSIGN and cannot be undone."),
                        primaryButton: .destructive(Text("Delete")) {
                            performDelete(target)
                        },
                        secondaryButton: .cancel()
                    )
                case .error(let message):
                    return Alert(
                        title: Text("Could not import IPA"),
                        message: Text(message),
                        dismissButton: .default(Text("OK"))
                    )
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Library")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text("Imported IPAs and signed packages.")
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textSecondary)
            }

            Spacer()

            Button {
                Haptics.tap()
                showImporter = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Theme.accent.opacity(0.11)))
                    .overlay(Circle().strokeBorder(Theme.accent.opacity(0.22), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 6)
    }

    private var segmentedControl: some View {
        HStack(spacing: 5) {
            segment(title: "Imported", count: library.imported.count, index: 0)
            segment(title: "Signed", count: library.signed.count, index: 1)
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
    }

    private func segment(title: String, count: Int, index: Int) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                tab = index
            }
        } label: {
            HStack(spacing: 6) {
                Text(title)
                Text("\(count)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(tab == index ? Color.black.opacity(0.6) : Theme.textTertiary)
            }
            .font(.system(size: 12.5, weight: .bold, design: .rounded))
            .foregroundStyle(tab == index ? Color.black.opacity(0.82) : Theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(tab == index ? Theme.accent : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var content: some View {
        if tab == 0 {
            if library.imported.isEmpty {
                GlassCard {
                    EmptyStateView(
                        icon: "square.and.arrow.down",
                        title: "No imported IPAs",
                        message: "Import an .ipa file to sign it with one of your certificates.",
                        actionTitle: "Import IPA"
                    ) {
                        showImporter = true
                    }
                }
            } else {
                LazyVStack(spacing: 11) {
                    ForEach(library.imported) { app in
                        Button {
                            Haptics.tap()
                            activeSheet = .sign(app)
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
                        .contextMenu {
                            Button {
                                activeSheet = .sign(app)
                            } label: {
                                Label("Sign", systemImage: "signature")
                            }
                            Button(role: .destructive) {
                                alert = .delete(.imported(app))
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        } else {
            if library.signed.isEmpty {
                GlassCard {
                    EmptyStateView(
                        icon: "square.stack.3d.up",
                        title: "No signed IPAs",
                        message: "Sign an imported IPA and it will show up here, ready to share.",
                        actionTitle: "Go to imported"
                    ) {
                        tab = 0
                    }
                }
            } else {
                LazyVStack(spacing: 11) {
                    ForEach(library.signed) { app in
                        Button {
                            Haptics.tap()
                            activeSheet = .signed(app)
                        } label: {
                            AppRow(
                                iconURL: app.iconURL,
                                title: app.displayName,
                                subtitle: "\(app.versionDisplay) · \(app.certificateName)",
                                sizeText: app.size.formattedBytes,
                                dateText: app.signedAt.shortDay
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                activeSheet = .share(app.fileURL)
                            } label: {
                                Label("Share", systemImage: "square.and.arrow.up")
                            }
                            Button(role: .destructive) {
                                alert = .delete(.signed(app))
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }

    private func performDelete(_ target: DeleteTarget) {
        switch target {
        case .imported(let app):
            library.delete(app)
        case .signed(let app):
            library.delete(app)
        }
        Haptics.warning()
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            guard url.pathExtension.lowercased() == "ipa" else {
                alert = .error("Choose a .ipa file, not a .\(url.pathExtension) file.")
                return
            }
            isImporting = true
            Task {
                do {
                    let app = try await library.importIPA(from: url)
                    isImporting = false
                    tab = 0
                    activeSheet = .sign(app)
                    Haptics.success()
                } catch {
                    isImporting = false
                    alert = .error(error.localizedDescription)
                    Haptics.error()
                }
            }
        case .failure(let error):
            if (error as NSError).code == NSUserCancelledError {
                return
            }
            alert = .error(error.localizedDescription)
        }
    }
}

private enum LibrarySheet: Identifiable {
    case sign(ImportedApp)
    case signed(SignedApp)
    case share(URL)

    var id: String {
        switch self {
        case .sign(let app): return "sign-\(app.id)"
        case .signed(let app): return "signed-\(app.id)"
        case .share(let url): return "share-\(url.path)"
        }
    }
}

private enum LibraryAlert: Identifiable {
    case delete(DeleteTarget)
    case error(String)

    var id: String {
        switch self {
        case .delete(let target): return "delete-\(target.id)"
        case .error(let message): return "error-\(message)"
        }
    }
}

private enum DeleteTarget: Identifiable {
    case imported(ImportedApp)
    case signed(SignedApp)

    var id: UUID {
        switch self {
        case .imported(let app): return app.id
        case .signed(let app): return app.id
        }
    }
}
