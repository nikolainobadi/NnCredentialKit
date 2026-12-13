/// Which email the kit just sent, and to which address.
public enum EmailSentKind: Sendable, Equatable, Identifiable {
    case verification(email: String)

    /// The user is signed out once they tap the link and must sign in with `newEmail`.
    case emailChange(newEmail: String)
}


// MARK: - Helpers
public extension EmailSentKind {
    var id: String {
        switch self {
        case .verification(let email):
            return "verification-\(email)"
        case .emailChange(let newEmail):
            return "emailChange-\(newEmail)"
        }
    }

    /// The address the email was sent to.
    var email: String {
        switch self {
        case .verification(let email):
            return email
        case .emailChange(let newEmail):
            return newEmail
        }
    }

    var isEmailChange: Bool {
        if case .emailChange = self {
            return true
        }

        return false
    }
}
