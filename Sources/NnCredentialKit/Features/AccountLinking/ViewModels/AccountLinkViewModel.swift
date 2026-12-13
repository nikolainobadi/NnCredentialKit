import Foundation
import Observation

/// Drives account link/unlink actions.
@MainActor
@Observable
public final class AccountLinkViewModel {
    public var providers: [AuthProvider]

    /// When true, hides the button for the only linked provider.
    public let preventUnlinkingLastProvider: Bool

    private let debugEnabled: Bool
    private let delegate: AccountLinkDelegate
    private let reauthenticator: Reauthenticator
    private let credentialProvider: CredentialTypeProvider

    /// Initializes the view model with the given parameters.
    /// - Parameters:
    ///   - providers: The initial list of providers.
    ///   - delegate: The delegate responsible for handling account link actions.
    ///   - reauthenticator: The reauthenticator responsible for handling reauthentication.
    ///   - credentialProvider: The provider responsible for loading credentials.
    ///   - preventUnlinkingLastProvider: When true, hides the link button if the provider is the only one linked. Defaults to false.
    ///   - debugEnabled: When `true`, prints account link details to the console. Nothing is printed when `false` (default).
    init(providers: [AuthProvider] = [], delegate: AccountLinkDelegate, reauthenticator: Reauthenticator, credentialProvider: CredentialTypeProvider, preventUnlinkingLastProvider: Bool = false, debugEnabled: Bool = false) {
        self.delegate = delegate
        self.providers = providers
        self.debugEnabled = debugEnabled
        self.reauthenticator = reauthenticator
        self.credentialProvider = credentialProvider
        self.preventUnlinkingLastProvider = preventUnlinkingLastProvider
    }
}


// MARK: - Actions
public extension AccountLinkViewModel {
    func loadProviders() {
        providers = delegate.loadSupportedProviders()
    }

    /// Returns false only for the last linked provider when `preventUnlinkingLastProvider` is set.
    func shouldShowButton(for provider: AuthProvider) -> Bool {
        guard preventUnlinkingLastProvider else { return true }
        guard provider.isLinked else { return true }

        let linkedProviderCount = providers.filter { $0.isLinked }.count
        return linkedProviderCount > 1
    }

    /// Links the provider if unlinked, otherwise unlinks it, then reloads providers.
    @discardableResult
    func linkAction(_ provider: AuthProvider) async throws -> AccountLinkActionResult {
        let result: AccountLinkActionResult

        if provider.isLinked {
            log("Starting unlink action for \(provider.type) provider")
            result = try await unlinkAccount(provider)
        } else {
            log("Starting link action for \(provider.type) provider")
            result = try await linkAccount(provider)
        }

        log("Link action finished with result: \(result)")
        loadProviders()

        return result
    }
}


// MARK: - Private Methods
private extension AccountLinkViewModel {
    func linkAccount(_ provider: AuthProvider, credentialType: CredentialType? = nil) async throws -> AccountLinkActionResult {
        guard let credentialType = try await credentialProvider.loadCredential(provider.type) else {
            log("Credential loading canceled, link action aborted")
            return .canceled
        }

        try await linkAccountToCredential(credentialType)

        return .success
    }
    
    func linkAccountToCredential(_ credentialType: CredentialType) async throws {
        try await handleResult(delegate.linkProvider(with: credentialType)) { [unowned self] in
            try await linkAccountToCredential(credentialType)
        }
    }
    
    func unlinkAccount(_ provider: AuthProvider) async throws -> AccountLinkActionResult {
        guard providers.filter({ $0.isLinked }).count > 1 else {
            log("Cannot unlink the only linked provider")
            throw CredentialError.cannotUnlinkOnlyProvider
        }

        try await handleResult(delegate.unlinkProvider(provider.type)) { [unowned self] in
            _ = try await unlinkAccount(provider)
        }

        return .success
    }
    
    /// On `.reauthRequired`, reauthenticates and then retries via `action`.
    func handleResult(_ result: AccountCredentialResult, actionAfterReauth action: @escaping () async throws -> Void) async throws {
        switch result {
        case .success:
            break
        case .failure(let error):
            log("Credential operation failed: \(error.localizedDescription)")
            throw error
        case .reauthRequired:
            log("Reauthentication required, starting reauth flow")
            try await reauthenticator.start(actionAfterReauth: action)
        }
    }

    func log(_ message: String) {
        CredentialKitLogger.log(message, isEnabled: debugEnabled)
    }
}
