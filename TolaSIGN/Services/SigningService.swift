import Combine
import Dispatch
import Foundation
import UIKit

@MainActor
final class SigningService: ObservableObject {
    @Published private(set) var isSigning = false
    @Published private(set) var stage: SigningStage = .idle
    @Published private(set) var errorMessage: String?

    func sign(
        app: ImportedApp,
        certificate: SigningCertificate,
        secret: CertificateSecret,
        options: SigningOptions
    ) async throws -> SignedApp {
        guard !isSigning else {
            throw TolaSIGNError.underlying("A signing job is already running.")
        }

        isSigning = true
        stage = .preparing
        errorMessage = nil
        UIApplication.shared.isIdleTimerDisabled = true

        defer {
            UIApplication.shared.isIdleTimerDisabled = false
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
                            options: options
                        ) { stage in
                            Task { @MainActor in
                                guard self.stage != .done,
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

            stage = .done
            return signed
        } catch {
            stage = .failed
            errorMessage = error.localizedDescription
            throw error
        }
    }

    func reset() {
        stage = .idle
        errorMessage = nil
    }
}
