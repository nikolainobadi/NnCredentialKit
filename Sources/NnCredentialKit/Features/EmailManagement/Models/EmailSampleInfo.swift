/// What the app's emails look like, shown on `EmailSentView` so users can find them (including in Spam).
///
/// Must match the app's email templates (for Firebase: Authentication > Templates).
public struct EmailSampleInfo: Sendable, Equatable {
    public let senderName: String
    public let senderAddress: String
    public let verification: Template
    public let emailChange: Template

    /// Initializes the sample info.
    /// - Parameters:
    ///   - senderName: The sender name shown in the inbox.
    ///   - senderAddress: The sender address, e.g. `noreply@<project>.firebaseapp.com`.
    ///   - verification: The email-verification template.
    ///   - emailChange: The verify-before-update (email change) template.
    public init(senderName: String, senderAddress: String, verification: Template, emailChange: Template) {
        self.senderName = senderName
        self.senderAddress = senderAddress
        self.verification = verification
        self.emailChange = emailChange
    }
}


// MARK: - Template
public extension EmailSampleInfo {
    /// The parts of one email template shown in the sample card.
    struct Template: Sendable, Equatable {
        public let subject: String
        public let previewText: String
        public let buttonText: String

        public init(subject: String, previewText: String, buttonText: String) {
            self.subject = subject
            self.previewText = previewText
            self.buttonText = buttonText
        }
    }

    /// The template matching `kind`.
    func template(for kind: EmailSentKind) -> Template {
        switch kind {
        case .verification:
            return verification
        case .emailChange:
            return emailChange
        }
    }
}
