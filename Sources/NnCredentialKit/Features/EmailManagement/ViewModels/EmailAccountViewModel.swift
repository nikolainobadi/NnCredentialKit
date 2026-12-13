import Foundation
import Observation

/// Drives email verification and email change for an email/password account.
///
/// Errors are stored in `error` for the view to display rather than thrown.
/// A cancelled reauthentication is not treated as an error.
@MainActor
@Observable
public final class EmailAccountViewModel {
    /// `nil` until loaded, or when the account has no email/password provider.
    public private(set) var status: EmailAccountStatus?

    /// The new email address being entered.
    public var newEmail = ""

    /// The user's current password, used to reauthenticate before the email change.
    public var currentPassword = ""

    /// Set while `ChangeEmailView` should be shown by `EmailStatusSection`.
    public var isShowingChangeEmail = false

    /// Set when an email was sent; drives the "email sent" sheet.
    public var sentEmail: EmailSentKind?

    /// The address a change link was last sent to.
    public private(set) var pendingNewEmail: String?

    /// A corrected address to offer the user before sending the change link. Set to `nil` to dismiss it.
    public var emailSuggestion: String?

    /// The last error, for the view to display. Set to `nil` to dismiss it.
    public var error: Error?

    public private(set) var isSubmitting = false

    /// Whether `refreshStatus()` has finished at least once, successfully or not.
    public private(set) var hasLoadedStatus = false

    /// When resending becomes available again; `nil` before anything is sent.
    public private(set) var resendAvailableAt: Date?

    /// The input the user chose to keep despite a suggestion; that exact input is not prompted again.
    @ObservationIgnored private var dismissedSuggestionInput: String?

    private let debugEnabled: Bool
    private let now: () -> Date
    private let resendCooldown: TimeInterval
    private let delegate: EmailAccountDelegate
    private let reauthenticator: Reauthenticator
    private let pendingStore: PendingEmailChangeStore
    private let suggestionProvider: (@Sendable (String) -> String?)?

    /// Initializes the view model with the given dependencies.
    /// - Parameters:
    ///   - status: The initial email status.
    ///   - delegate: The delegate responsible for the email operations and reauthentication.
    ///   - reauthenticator: Runs the reauthentication flow when the delegate returns `.reauthRequired`.
    ///   - pendingStore: Remembers the requested new email.
    ///   - resendCooldown: Seconds before an email can be sent again.
    ///   - emailSuggestion: Returns a corrected address for a likely typo, or `nil`.
    ///   - now: The current date; injected for testing.
    ///   - debugEnabled: When `true`, prints email workflow details to the console. Nothing is printed when `false` (default).
    init(
        status: EmailAccountStatus? = nil,
        delegate: EmailAccountDelegate,
        reauthenticator: Reauthenticator,
        pendingStore: PendingEmailChangeStore,
        resendCooldown: TimeInterval = 60,
        emailSuggestion: (@Sendable (String) -> String?)? = nil,
        now: @escaping () -> Date = { .now },
        debugEnabled: Bool = false
    ) {
        self.now = now
        self.status = status
        self.delegate = delegate
        self.debugEnabled = debugEnabled
        self.pendingStore = pendingStore
        self.resendCooldown = resendCooldown
        self.reauthenticator = reauthenticator
        self.suggestionProvider = emailSuggestion
    }
}


// MARK: - Init
public extension EmailAccountViewModel {
    /// Initializes the view model with a delegate and the kit's default reauthentication flow.
    /// - Parameters:
    ///   - delegate: The delegate responsible for the email operations and reauthentication.
    ///   - pendingStore: Remembers the requested new email. Defaults to `PendingEmailChangeStore()`.
    ///   - resendCooldown: Seconds before an email can be sent again. Defaults to 60.
    ///   - emailSuggestion: Returns a corrected address for a likely typo, or `nil`; for example NnLoginUI's `NnEmailTypoChecker().suggestion(for:)`. Defaults to no suggestions.
    ///   - debugEnabled: When `true`, prints email workflow details to the console. Nothing is printed when `false` (default).
    convenience init(
        delegate: EmailAccountDelegate,
        pendingStore: PendingEmailChangeStore = .init(),
        resendCooldown: TimeInterval = 60,
        emailSuggestion: (@Sendable (String) -> String?)? = nil,
        debugEnabled: Bool = false
    ) {
        let credentialProvider = CredentialManager(appleSignInScopes: [], debugEnabled: debugEnabled)
        let reauthenticator = ReauthenticationManager(delegate: delegate, credentialProvider: credentialProvider, debugEnabled: debugEnabled)
        self.init(delegate: delegate, reauthenticator: reauthenticator, pendingStore: pendingStore, resendCooldown: resendCooldown, emailSuggestion: emailSuggestion, debugEnabled: debugEnabled)
    }
}


// MARK: - DisplayData
public extension EmailAccountViewModel {
    /// A displayable message for `error`.
    var errorMessage: String? {
        guard let error else {
            return nil
        }

        if let emailError = error as? EmailChangeError {
            return emailError.message
        }

        return error.localizedDescription
    }

    /// Whether the cooldown since the last send has passed.
    var isResendAvailable: Bool {
        return secondsUntilResend(at: now()) == 0
    }

    /// Whole seconds left in the resend cooldown at `date`, or 0 when resending is available.
    func secondsUntilResend(at date: Date) -> Int {
        guard let resendAvailableAt else {
            return 0
        }

        return max(0, Int(resendAvailableAt.timeIntervalSince(date).rounded(.up)))
    }
}


// MARK: - Actions
public extension EmailAccountViewModel {
    func refreshStatus() async {
        do {
            status = try await delegate.loadEmailAccountStatus()
            log("Loaded email status, hasEmailAccount: \(status != nil), isVerified: \(status?.isVerified ?? false)")
        } catch {
            handle(error)
        }

        hasLoadedStatus = true
    }

    func sendVerification() async {
        await perform {
            guard let status else {
                throw EmailChangeError.noEmailAccount
            }

            log("Sending verification email")
            try await runWithReauth { [delegate] in
                await delegate.sendEmailVerification()
            }

            didSend(.verification(email: status.email))
        }
    }

    /// Clears the form and asks `EmailStatusSection` to show `ChangeEmailView`.
    func startChangingEmail() {
        newEmail = ""
        currentPassword = ""
        emailSuggestion = nil
        dismissedSuggestionInput = nil
        isShowingChangeEmail = true
    }

    /// Validates the form, offers a typo suggestion if there is one, then reauthenticates and sends the change link.
    func submitEmailChange() async {
        await perform {
            guard let status else {
                throw EmailChangeError.noEmailAccount
            }

            let email = newEmail.trimmingCharacters(in: .whitespacesAndNewlines)

            try validate(email, currentEmail: status.email, password: currentPassword)

            if let suggestion = suggestion(for: email) {
                log("Offering email suggestion")
                emailSuggestion = suggestion
                return
            }

            try await changeEmail(to: email, currentEmail: status.email)
        }
    }

    /// Replaces the typed email with `suggestion` and continues.
    func acceptSuggestion(_ suggestion: String) async {
        newEmail = suggestion
        dismissedSuggestionInput = suggestion
        emailSuggestion = nil
        await submitEmailChange()
    }

    /// Keeps the typed email and continues; the same input is not prompted again.
    func keepTypedEmail() async {
        dismissedSuggestionInput = newEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        emailSuggestion = nil
        await submitEmailChange()
    }

    /// Sends the last email again once the cooldown has passed. The email change resend needs no password.
    func resend() async {
        guard let sentEmail, isResendAvailable else {
            return
        }

        await perform {
            log("Resending email")
            switch sentEmail {
            case .verification:
                try await runWithReauth { [delegate] in
                    await delegate.sendEmailVerification()
                }
            case .emailChange(let newEmail):
                try await runWithReauth { [delegate] in
                    await delegate.changeEmail(to: newEmail)
                }
                pendingStore.save(newEmail, date: now())
            }

            startCooldown()
        }
    }

    /// Dismisses the "email sent" sheet; after an email change it also closes the change form.
    func finishEmailSent() {
        if sentEmail?.isEmailChange == true {
            isShowingChangeEmail = false
        }

        sentEmail = nil
    }
}


// MARK: - Private Methods
private extension EmailAccountViewModel {
    func perform(_ action: () async throws -> Void) async {
        isSubmitting = true
        defer { isSubmitting = false }

        do {
            try await action()
        } catch {
            handle(error)
        }
    }

    func changeEmail(to email: String, currentEmail: String) async throws {
        log("Reauthenticating with current password before email change")
        try await delegate.reauthenticate(with: .emailPassword(email: currentEmail, password: currentPassword))

        log("Sending email change link")
        try await runWithReauth { [delegate] in
            await delegate.changeEmail(to: email)
        }

        pendingStore.save(email, date: now())
        pendingNewEmail = email
        currentPassword = ""
        didSend(.emailChange(newEmail: email))
    }

    /// On `.reauthRequired`, reauthenticates and retries once; a second `.reauthRequired` throws.
    func runWithReauth(_ operation: @escaping () async -> AccountCredentialResult) async throws {
        switch await operation() {
        case .success:
            return
        case .failure(let error):
            throw error
        case .reauthRequired:
            log("Reauthentication required, starting reauth flow")
            try await reauthenticator.start {
                switch await operation() {
                case .success:
                    return
                case .failure(let error):
                    throw error
                case .reauthRequired:
                    throw EmailChangeError.reauthenticationStillRequired
                }
            }
        }
    }

    func validate(_ email: String, currentEmail: String, password: String) throws {
        guard !email.isEmpty else {
            throw EmailChangeError.emptyEmail
        }

        guard email.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil else {
            throw EmailChangeError.invalidEmail
        }

        guard currentEmail.caseInsensitiveCompare(email) != .orderedSame else {
            throw EmailChangeError.sameEmail
        }

        guard !password.isEmpty else {
            throw EmailChangeError.emptyPassword
        }
    }

    func suggestion(for email: String) -> String? {
        guard email != dismissedSuggestionInput, let suggestion = suggestionProvider?(email) else {
            return nil
        }

        return suggestion.caseInsensitiveCompare(email) == .orderedSame ? nil : suggestion
    }

    func didSend(_ kind: EmailSentKind) {
        startCooldown()
        sentEmail = kind
    }

    func startCooldown() {
        resendAvailableAt = now().addingTimeInterval(resendCooldown)
    }

    func handle(_ error: Error) {
        if case CredentialError.cancelled = error {
            log("Reauthentication canceled")
            return
        }

        log("Email workflow failed: \(error.localizedDescription)")
        self.error = error
    }

    func log(_ message: String) {
        CredentialKitLogger.log(message, isEnabled: debugEnabled)
    }
}
