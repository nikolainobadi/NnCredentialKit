import Foundation

@MainActor
final class ReauthenticationManager {
    private let debugEnabled: Bool
    private let delegate: ReauthenticationDelegate
    private let credentialProvider: CredentialReauthenticationProvider

    /// Initializes the manager with the specified delegate and credential provider.
    /// - Parameters:
    ///   - delegate: The delegate responsible for handling reauthentication actions.
    ///   - credentialProvider: The provider responsible for loading reauthentication credentials.
    ///   - debugEnabled: When `true`, prints reauthentication details to the console. Nothing is printed when `false` (default).
    init(delegate: ReauthenticationDelegate, credentialProvider: CredentialReauthenticationProvider, debugEnabled: Bool = false) {
        self.delegate = delegate
        self.debugEnabled = debugEnabled
        self.credentialProvider = credentialProvider
    }
}


// MARK: - Reauthenticator
extension ReauthenticationManager: Reauthenticator {
    func start(actionAfterReauth: @escaping () async throws -> Void) async throws {
        let linkedProviders = delegate.loadLinkedProviders().filter({ $0.isLinked })

        log("Starting reauthentication with \(linkedProviders.count) linked provider(s)")

        if linkedProviders.isEmpty {
            log("No linked providers available, reauthentication aborted")
            throw CredentialError.emptyAuthProviders
        }

        guard let selectedCredentialType = try await credentialProvider.loadReauthCredential(linkedProviders: linkedProviders) else {
            log("Reauthentication canceled")
            throw CredentialError.cancelled
        }

        try await delegate.reauthenticate(with: selectedCredentialType)
        log("Reauthentication successful, performing follow-up action")
        try await actionAfterReauth()
    }
}


// MARK: - Private Methods
private extension ReauthenticationManager {
    func log(_ message: String) {
        CredentialKitLogger.log(message, isEnabled: debugEnabled)
    }
}
