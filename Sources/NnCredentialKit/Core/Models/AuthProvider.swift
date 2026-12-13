import Foundation

/// An authentication provider and the email linked to it, if any.
public struct AuthProvider: Hashable, Sendable {
    /// Empty when the provider is not linked.
    public let linkedEmail: String
    
    public let type: AuthProviderType
    
    /// Initializes the structure with the given email and provider type.
    /// - Parameters:
    ///   - linkedEmail: The email address linked to this provider.
    ///   - type: The type of the authentication provider.
    public init(linkedEmail: String, type: AuthProviderType) {
        self.linkedEmail = linkedEmail
        self.type = type
    }
}


// MARK: - Helpers
extension AuthProvider {
    var isLinked: Bool {
        return !linkedEmail.isEmpty
    }
    
    var name: String {
        switch type {
        case .apple: 
            return "Apple ID"
        case .google: 
            return "Google Account"
        case .emailPassword: 
            return "Email Address"
        }
    }
}


// MARK: - Dependencies
public enum AuthProviderType: String, CaseIterable, Sendable {
    case apple, google, emailPassword
}
