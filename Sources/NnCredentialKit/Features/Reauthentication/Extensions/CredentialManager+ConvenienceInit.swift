import AuthenticationServices

extension CredentialManager {
    /// Initializes the manager with default dependencies for handling Apple Sign-In.
    /// - Parameters:
    ///   - appleSignInScopes: The scopes to request during Apple Sign-In.
    ///   - emailSuggestion: Returns a corrected address for a likely typo in a new sign-up email, or `nil` to accept it as typed. Defaults to `nil` (no check).
    ///   - debugEnabled: When `true`, prints credential workflow details to the console. Nothing is printed when `false` (default).
    convenience init(appleSignInScopes: [ASAuthorization.Scope], emailSuggestion: (@Sendable (String) -> String?)? = nil, debugEnabled: Bool = false) {
        let alertHandler = CredentialAlertHandler()
        let socialProvider = SocialCredentialManager(appleSignInScopes: appleSignInScopes, debugEnabled: debugEnabled)
        self.init(alertHandler: alertHandler, socialCredentialProvider: socialProvider, emailSuggestion: emailSuggestion, debugEnabled: debugEnabled)
    }
}
