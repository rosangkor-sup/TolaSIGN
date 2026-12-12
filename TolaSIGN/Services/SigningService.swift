import Combine
import Dispatch
import Foundation
import UIKit

@MainActor
final class SigningService: ObservableObject {
    @Published private(set) var isSigning = false
    @Published private(set) var stage: SigningStage = .idle
    @Published private(set) var errorMessage: String?
    private var activeJob: UUID?

    func sign(
        app: ImportedApp,
        certificate: SigningCertificate,
        secret: CertificateSecret,
        options: SigningOptions,
        library: AppLibrary
    ) async throws -> SignedApp {
        guard !isSigning else {
            throw TolaSIGNError.underlying("A signing job is already running.")
        }

        let request = try SigningRequest(app: app, certificate: certificate, options: options)
        guard certificate.profileExpiration > Date() else {
            throw TolaSIGNError.profileExpired(certificate.profileExpiration)
        }
        if let existing = library.signedApp(for: request) {
            stage = .done
            errorMessage = nil
            return existing
        }

        let job = UUID()
        activeJob = job
        isSigning = true
        stage = .preparing
        errorMessage = nil
        let hadIdleTimerDisabled = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true

        defer {
            UIApplication.shared.isIdleTimerDisabled = hadIdleTimerDisabled
            activeJob = nil
            isSigning = false
        }

        do {
            let signed: SignedApp = try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let engine = SigningEngine()
                    do {
                        let result = try engine.sign(
                            app: app,
                            certificate: certificate,
                            secret: secret,
                            request: request
                        ) { stage in
                            Task { @MainActor in
                                guard self.activeJob == job,
                                      self.stage != .done,
                                      self.stage != .failed,
                                      self.stage.progress <= stage.progress else { return }
                                self.stage = stage
                            }
                        }
                        continuation.resume(returning: result)
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }

            do {
                let current = try SigningRequest(app: app, certificate: certificate, options: options)
                guard current == request else {
                    throw TolaSIGNError.underlying("The original IPA changed while it was signing. Try again.")
                }
                try library.addSigned(signed)
            } catch {
                try? FileManager.default.removeItem(at: signed.fileURL)
                throw error
            }

            stage = .done
            return signed
        } catch {
            stage = .failed
            errorMessage = error.localizedDescription
            throw error
        }
    }

    func reset() {
        guard !isSigning else { return }
        stage = .idle
        errorMessage = nil
    }
}
