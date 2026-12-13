public enum AppleSignInError: Error {
    /// Apple returned an unexpected credential type, or no nonce was pending.
    case invalidState
    
    case unableToFetchIdentityToken
    
    case unableToSerializeToken
    
    case canceled
}
