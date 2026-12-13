/// Deletes the user's account; return `.reauthRequired` to trigger reauthentication and a retry.
public protocol DeleteAccountDelegate: ReauthenticationDelegate {
    func deleteAccount() async -> AccountCredentialResult
}

/// Supplies linked providers and performs reauthentication.
public protocol ReauthenticationDelegate: Sendable {
    func loadLinkedProviders() -> [AuthProvider]
    
    func reauthenticate(with credientialType: CredentialType) async throws
}

/// Links and unlinks providers; return `.reauthRequired` to trigger reauthentication and a retry.
public protocol AccountLinkDelegate: ReauthenticationDelegate {
    /// All providers the app supports; unlinked ones have an empty `linkedEmail`.
    func loadSupportedProviders() -> [AuthProvider]
    
    func linkProvider(with type: CredentialType) async -> AccountCredentialResult
    
    func unlinkProvider(_ type: AuthProviderType) async -> AccountCredentialResult
}


// MARK: - AccountLinkButtonDelegate
public struct AccountLinkButtonDelegate: Sendable {
    private let provider: AuthProvider
    private let onLinkAction: @Sendable (AuthProvider) async throws -> AccountLinkActionResult

    init(provider: AuthProvider, onLinkAction: @Sendable @escaping (AuthProvider) async throws -> AccountLinkActionResult) {
        self.provider = provider
        self.onLinkAction = onLinkAction
    }
}

public extension AccountLinkButtonDelegate {
    var buttonText: String {
        return provider.isLinked ? "Unlink" : "Link"
    }

    @discardableResult
    func linkAction() async throws -> AccountLinkActionResult {
        try await onLinkAction(provider)
    }
}

/// Loads email status, sends verification, and changes the sign-in email; return `.reauthRequired` to trigger reauthentication and a retry.
public protocol EmailAccountDelegate: ReauthenticationDelegate {
    /// Returns `nil` when the account has no email/password provider.
    /// Refresh the user first (Firebase `reload()`), or `isVerified` stays stale after the user verifies in Mail.
    func loadEmailAccountStatus() async throws -> EmailAccountStatus?

    func sendEmailVerification() async -> AccountCredentialResult

    /// Sends a verify-before-update link to `newEmail`.
    /// The kit has already called `reauthenticate(with: .emailPassword(...))` with the user's current password.
    func changeEmail(to newEmail: String) async -> AccountCredentialResult
}
