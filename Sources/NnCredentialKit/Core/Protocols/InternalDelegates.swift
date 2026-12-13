@MainActor
protocol Reauthenticator {
    /// Runs `actionAfterReauth` only after reauthentication succeeds.
    func start(actionAfterReauth: @escaping () async throws -> Void) async throws
}

@MainActor
protocol CredentialTypeProvider {
    /// Returns `nil` if the user cancels.
    func loadCredential(_ type: AuthProviderType) async throws -> CredentialType?
}

@MainActor
protocol CredentialReauthenticationProvider {
    /// Returns `nil` if the user cancels.
    func loadReauthCredential(linkedProviders: [AuthProvider]) async throws -> CredentialType?
}
