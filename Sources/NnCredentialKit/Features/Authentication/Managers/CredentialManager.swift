import Foundation

/// Collects credentials from the user via alerts or social sign-in.
@MainActor
final class CredentialManager {
    private let debugEnabled: Bool
    private let alertHandler: CredentialAlerts
    private let socialCredentialProvider: SocialCredentialProvider
    private let emailSuggestion: (@Sendable (String) -> String?)?

    /// Initializes the manager with the specified alert handler and social credential provider.
    /// - Parameters:
    ///   - alertHandler: The handler responsible for displaying alerts.
    ///   - socialCredentialProvider: The provider responsible for loading social credentials.
    ///   - emailSuggestion: Returns a corrected address for a likely typo in a new sign-up email, or `nil` to accept it as typed. Defaults to `nil` (no check).
    ///   - debugEnabled: When `true`, prints credential workflow details to the console. Nothing is printed when `false` (default).
    init(alertHandler: CredentialAlerts, socialCredentialProvider: SocialCredentialProvider, emailSuggestion: (@Sendable (String) -> String?)? = nil, debugEnabled: Bool = false) {
        self.alertHandler = alertHandler
        self.debugEnabled = debugEnabled
        self.emailSuggestion = emailSuggestion
        self.socialCredentialProvider = socialCredentialProvider
    }
}

// MARK: - CredentialTypeProvider
extension CredentialManager: CredentialTypeProvider {
    func loadCredential(_ type: AuthProviderType) async throws -> CredentialType? {
        log("Loading credential for \(type) provider")
        switch type {
        case .apple: return try await .init(appleCredential: loadAppleCredential())
        case .google: return try await .init(googleCredential: loadGoogleCredential())
        case .emailPassword: return try await loadNewEmailSignUpCredential()
        }
    }
}

// MARK: - CredentialReauthenticationProvider
extension CredentialManager: CredentialReauthenticationProvider {
    func loadReauthCredential(linkedProviders: [AuthProvider]) async throws -> CredentialType? {
        log("Loading reauthentication credential (\(linkedProviders.count) linked provider(s))")
        guard let selectedProvider = try await selectProvider(from: linkedProviders) else {
            log("Provider selection canceled")
            return nil
        }

        log("Selected \(selectedProvider.type) provider for reauthentication")
        switch selectedProvider.type {
        case .apple: return try await .init(appleCredential: loadAppleCredential())
        case .google: return try await .init(googleCredential: loadGoogleCredential())
        case .emailPassword: return await loadEmailReauthenticationCredential(selectedProvider.linkedEmail)
        }
    }
}

// MARK: - Private Methods
private extension CredentialManager {
    func loadAppleCredential() async throws -> AppleCredentialInfo? {
        try await socialCredentialProvider.loadAppleCredential()
    }
    
    func loadGoogleCredential() async throws -> GoogleCredentialInfo? {
        try await socialCredentialProvider.loadGoogleCredential()
    }
    
    func selectProvider(from linkedProviders: [AuthProvider]) async throws -> AuthProvider? {
        if linkedProviders.isEmpty {
            log("No linked providers available for reauthentication")
            throw CredentialError.emptyAuthProviders
        }
        return try await withCheckedThrowingContinuation { continuation in
            alertHandler.showReauthenticationAlert(providers: linkedProviders) { result in
                continuation.resume(returning: result)
            }
        }
    }
    
    func loadEmailReauthenticationCredential(_ email: String) async -> CredentialType? {
        guard let password = await alertHandler.loadPassword("Please enter the password for the email: \(email)") else {
            log("Password entry canceled")
            return nil
        }
        return .emailPassword(email: email, password: password)
    }

    func loadNewEmailSignUpCredential() async throws -> CredentialType? {
        guard let info = await alertHandler.loadEmailSignUpInfo() else {
            log("Email sign-up canceled")
            return nil
        }
        guard info.passwordsMatch else {
            log("Email sign-up passwords do not match")
            throw CredentialError.passwordsMustMatch
        }

        let email = await resolveSuggestedEmail(info.email)

        return .emailPassword(email: email, password: info.password)
    }

    /// Asks the user to choose between the typed email and a suggested correction, when one differs beyond letter case.
    func resolveSuggestedEmail(_ typedEmail: String) async -> String {
        guard let suggestion = emailSuggestion?(typedEmail), suggestion.lowercased() != typedEmail.lowercased() else {
            return typedEmail
        }

        log("Offering email suggestion for new sign-up email")
        return await alertHandler.loadEmailSuggestionChoice(typedEmail: typedEmail, suggestion: suggestion)
    }

    func log(_ message: String) {
        CredentialKitLogger.log(message, isEnabled: debugEnabled)
    }
}

// MARK: - Dependencies
@MainActor
protocol CredentialAlerts {
    func loadEmailSignUpInfo() async -> EmailSignUpInfo?
    func loadPassword(_ message: String) async -> String?
    /// Returns the email the user chose: `suggestion` or `typedEmail`.
    func loadEmailSuggestionChoice(typedEmail: String, suggestion: String) async -> String
    func showReauthenticationAlert(providers: [AuthProvider], completion: @escaping (AuthProvider?) -> Void)
}

@MainActor
protocol SocialCredentialProvider {
    func loadAppleCredential() async throws -> AppleCredentialInfo?
    func loadGoogleCredential() async throws -> GoogleCredentialInfo?
}
