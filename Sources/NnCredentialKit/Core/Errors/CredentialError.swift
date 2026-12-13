import Foundation

/// Errors thrown by NnCredentialKit workflows.
public enum CredentialError: Error {
    /// The operation was cancelled by the user.
    case cancelled
    
    /// No linked providers were available for reauthentication.
    case emptyAuthProviders
    
    case passwordsMustMatch
    
    case cannotUnlinkOnlyProvider
}
