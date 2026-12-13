/// The outcome of a delegate operation. Return `.reauthRequired` for Firebase's `requiresRecentLogin` error.
public enum AccountCredentialResult: Sendable {
    case success
    
    /// The kit reauthenticates the user, then retries the operation.
    case reauthRequired
    
    case failure(Error)
}
