/// The sign-in email of an email/password account and whether it is verified.
public struct EmailAccountStatus: Sendable, Equatable {
    public let email: String
    public let isVerified: Bool

    public init(email: String, isVerified: Bool) {
        self.email = email
        self.isVerified = isVerified
    }
}
