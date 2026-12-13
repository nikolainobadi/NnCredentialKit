/// Errors thrown by the kit's email management workflow before or after the delegate is contacted.
///
/// Server-side errors (wrong password, email already in use) come from the app's delegate.
public enum EmailChangeError: Error, Equatable {
    case emptyEmail
    case invalidEmail
    case sameEmail
    case emptyPassword

    /// The account has no email/password provider, or its status has not been loaded.
    case noEmailAccount

    /// The delegate still required reauthentication after the user reauthenticated once.
    case reauthenticationStillRequired
}


// MARK: - Message
public extension EmailChangeError {
    /// A message suitable for displaying to the user.
    var message: String {
        switch self {
        case .emptyEmail:
            return "Please enter the new email address you would like to use."
        case .invalidEmail:
            return "That doesn't look like a valid email address. Please check it and try again."
        case .sameEmail:
            return "That's already your sign-in email. Please enter a different address."
        case .emptyPassword:
            return "Please enter your current password to confirm the change."
        case .noEmailAccount:
            return "This account doesn't sign in with an email and password."
        case .reauthenticationStillRequired:
            return "Please sign out, sign back in, and try again."
        }
    }
}
