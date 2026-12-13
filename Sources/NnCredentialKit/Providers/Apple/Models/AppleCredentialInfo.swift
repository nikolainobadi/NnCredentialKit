/// Credentials returned by Apple Sign-In.
public struct AppleCredentialInfo: Sendable {
    /// The raw nonce whose hash was sent with the request; needed to verify the identity token.
    public let nonce: String
    
    /// Apple only provides this on the first sign-in.
    public let email: String?
    
    /// Apple only provides this on the first sign-in.
    public let displayName: String?
    
    public let idTokenString: String
    
    /// Initializes the structure with the given parameters.
    /// - Parameters:
    ///   - email: The user's email address.
    ///   - displayName: The user's display name.
    ///   - idTokenString: The ID token string obtained from Apple Sign-In.
    ///   - nonce: A nonce used to verify the identity token.
    public init(email: String?, displayName: String?, idTokenString: String, nonce: String) {
        self.nonce = nonce
        self.email = email
        self.displayName = displayName
        self.idTokenString = idTokenString
    }
}
