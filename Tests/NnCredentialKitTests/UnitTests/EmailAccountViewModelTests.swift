import Testing
import Foundation
import Observation
@testable import NnCredentialKit

@MainActor
struct EmailAccountViewModelTests {
    @Test
    func `Starting values are empty`() {
        let delegate = makeSUT().delegate

        #expect(delegate.changedEmail == nil)
        #expect(delegate.reauthCredential == nil)
        #expect(!delegate.didSendVerification)
    }

    @Test
    func `Loads the account status from the delegate`() async throws {
        let accountStatus = makeStatus(isVerified: true)
        let sut = makeSUT(accountStatus: accountStatus, isStatusLoaded: false).sut

        await sut.refreshStatus()

        let status = try #require(sut.status)
        #expect(status == accountStatus)
    }

    @Test
    func `Shows an error when the status fails to load`() async {
        let sut = makeSUT(isStatusLoaded: false, throwError: true).sut

        await sut.refreshStatus()

        #expect(sut.error != nil)
    }

    @Test
    func `Marks the status as loaded when the account has no email provider`() async {
        let sut = makeSUT(accountStatus: nil, isStatusLoaded: false).sut

        await sut.refreshStatus()

        #expect(sut.hasLoadedStatus)
    }

    @Test
    func `Notifies observers when the status loads`() async {
        let sut = makeSUT(isStatusLoaded: false).sut
        let observer = ChangeObserver()

        withObservationTracking {
            _ = sut.status
        } onChange: {
            observer.recordChange()
        }
        await sut.refreshStatus()

        #expect(observer.didChange)
    }
}


// MARK: - Validation Tests
extension EmailAccountViewModelTests {
    @Test(arguments: [
        ("", "password", EmailChangeError.emptyEmail),
        ("   ", "password", EmailChangeError.emptyEmail),
        ("not-an-email", "password", EmailChangeError.invalidEmail),
        ("tester@gmail.com", "password", EmailChangeError.sameEmail),
        ("TESTER@Gmail.com", "password", EmailChangeError.sameEmail),
        ("new@gmail.com", "", EmailChangeError.emptyPassword)
    ])
    func `Rejects invalid email change input`(email: String, password: String, expectedError: EmailChangeError) async throws {
        let sut = makeSUT().sut

        sut.newEmail = email
        sut.currentPassword = password
        await sut.submitEmailChange()

        let error = try #require(sut.error as? EmailChangeError)
        #expect(error == expectedError)
    }

    @Test(arguments: ["", "not-an-email", "tester@gmail.com"])
    func `Does not contact delegate when the new email is invalid`(email: String) async {
        let result = makeSUT()

        result.sut.newEmail = email
        result.sut.currentPassword = "password"
        await result.sut.submitEmailChange()

        #expect(result.delegate.reauthCredential == nil)
        #expect(result.delegate.changedEmail == nil)
    }

    @Test
    func `Rejects an email change when the account has no email provider`() async throws {
        let sut = makeSUT(accountStatus: nil).sut

        sut.newEmail = "new@gmail.com"
        sut.currentPassword = "password"
        await sut.submitEmailChange()

        let error = try #require(sut.error as? EmailChangeError)
        #expect(error == .noEmailAccount)
    }
}


// MARK: - Email Change Tests
extension EmailAccountViewModelTests {
    @Test
    func `Reauthenticates with the current email and password before changing email`() async throws {
        let password = "password"
        let accountStatus = makeStatus()
        let result = makeSUT(accountStatus: accountStatus)

        result.sut.newEmail = "new@gmail.com"
        result.sut.currentPassword = password
        await result.sut.submitEmailChange()

        let credential = try #require(result.delegate.reauthCredential)
        guard case .emailPassword(let email, let sentPassword) = credential else {
            Issue.record("Expected an email/password credential")
            return
        }
        #expect(email == accountStatus.email)
        #expect(sentPassword == password)
    }

    @Test
    func `Sends the trimmed new email to the delegate`() async throws {
        let newEmail = "new@gmail.com"
        let result = makeSUT()

        result.sut.newEmail = "  \(newEmail)  "
        result.sut.currentPassword = "password"
        await result.sut.submitEmailChange()

        let changedEmail = try #require(result.delegate.changedEmail)
        #expect(changedEmail == newEmail)
    }

    @Test
    func `Does not request the email change when the password is rejected`() async {
        let result = makeSUT(throwError: true)

        await submitValidEmailChange(result.sut)

        #expect(result.delegate.changedEmail == nil)
    }

    @Test
    func `Shows the password error when the password is rejected`() async throws {
        let sut = makeSUT(throwError: true).sut

        await submitValidEmailChange(sut)

        let error = try #require(sut.error as? TestError)
        #expect(error == .reauth)
    }

    @Test
    func `Saves the pending email after the change link is sent`() async throws {
        let newEmail = "new@gmail.com"
        let result = makeSUT()

        await submitValidEmailChange(result.sut, newEmail: newEmail)

        let pendingEmail = try #require(result.pendingStore.consume())
        #expect(pendingEmail == newEmail)
    }

    @Test
    func `Shows the sent sheet for the new email after the change link is sent`() async throws {
        let newEmail = "new@gmail.com"
        let sut = makeSUT().sut

        await submitValidEmailChange(sut, newEmail: newEmail)

        let sentEmail = try #require(sut.sentEmail)
        #expect(sentEmail == .emailChange(newEmail: newEmail))
    }

    @Test
    func `Clears the password after the change link is sent`() async {
        let sut = makeSUT().sut

        await submitValidEmailChange(sut)

        #expect(sut.currentPassword.isEmpty)
    }

    @Test
    func `Shows the delegate error when the email change fails`() async throws {
        let sut = makeSUT(firstResult: .failure(TestError.network)).sut

        await submitValidEmailChange(sut)

        let error = try #require(sut.error as? TestError)
        #expect(error == .network)
    }

    @Test
    func `Does not save a pending email when the email change fails`() async {
        let result = makeSUT(firstResult: .failure(TestError.network))

        await submitValidEmailChange(result.sut)

        #expect(result.pendingStore.consume() == nil)
    }

    @Test
    func `Sends the change link after reauthentication when the delegate requires it`() async throws {
        let sut = makeSUT(firstResult: .reauthRequired, secondResult: .success).sut

        await submitValidEmailChange(sut)

        #expect(sut.sentEmail != nil)
    }

    @Test
    func `Stops retrying when reauthentication is still required after one retry`() async throws {
        let sut = makeSUT(firstResult: .reauthRequired, secondResult: .reauthRequired).sut

        await submitValidEmailChange(sut)

        let error = try #require(sut.error as? EmailChangeError)
        #expect(error == .reauthenticationStillRequired)
    }

    @Test
    func `Shows no error when the user cancels reauthentication`() async {
        let sut = makeSUT(firstResult: .reauthRequired, cancelReauth: true).sut

        await submitValidEmailChange(sut)

        #expect(sut.error == nil)
    }

    @Test
    func `Closes the change form when the email change sheet is finished`() async {
        let sut = makeSUT().sut

        sut.startChangingEmail()
        await submitValidEmailChange(sut)
        sut.finishEmailSent()

        #expect(!sut.isShowingChangeEmail)
    }
}


// MARK: - Suggestion Tests
extension EmailAccountViewModelTests {
    @Test
    func `Offers a suggestion for a likely typo`() async throws {
        let suggestion = "new@gmail.com"
        let sut = makeSUT(suggestion: suggestion).sut

        await submitValidEmailChange(sut, newEmail: "new@gmial.com")

        let offered = try #require(sut.emailSuggestion)
        #expect(offered == suggestion)
    }

    @Test
    func `Does not contact delegate while a suggestion is offered`() async {
        let result = makeSUT(suggestion: "new@gmail.com")

        await submitValidEmailChange(result.sut, newEmail: "new@gmial.com")

        #expect(result.delegate.reauthCredential == nil)
    }

    @Test
    func `Sends the suggested email when the suggestion is accepted`() async throws {
        let suggestion = "new@gmail.com"
        let result = makeSUT(suggestion: suggestion)

        await submitValidEmailChange(result.sut, newEmail: "new@gmial.com")
        let offered = try #require(result.sut.emailSuggestion)
        await result.sut.acceptSuggestion(offered)

        let changedEmail = try #require(result.delegate.changedEmail)
        #expect(changedEmail == suggestion)
    }

    @Test
    func `Sends the typed email when the user keeps it`() async throws {
        let typedEmail = "new@gmial.com"
        let result = makeSUT(suggestion: "new@gmail.com")

        await submitValidEmailChange(result.sut, newEmail: typedEmail)
        await result.sut.keepTypedEmail()

        let changedEmail = try #require(result.delegate.changedEmail)
        #expect(changedEmail == typedEmail)
    }

    @Test
    func `Offers a suggestion again after the user edits a kept email`() async {
        let sut = makeSUT(firstResult: .failure(TestError.network), suggestion: "new@gmail.com").sut

        await submitValidEmailChange(sut, newEmail: "new@gmial.com")
        await sut.keepTypedEmail()
        await submitValidEmailChange(sut, newEmail: "new@gmal.com")

        #expect(sut.emailSuggestion != nil)
    }
}


// MARK: - Verification Tests
extension EmailAccountViewModelTests {
    @Test
    func `Requests a verification email from the delegate`() async {
        let result = makeSUT()

        await result.sut.sendVerification()

        #expect(result.delegate.didSendVerification)
    }

    @Test
    func `Shows the sent sheet for the current email after verification is sent`() async throws {
        let accountStatus = makeStatus()
        let sut = makeSUT(accountStatus: accountStatus).sut

        await sut.sendVerification()

        let sentEmail = try #require(sut.sentEmail)
        #expect(sentEmail == .verification(email: accountStatus.email))
    }

    @Test
    func `Shows the delegate error when verification fails`() async throws {
        let sut = makeSUT(firstResult: .failure(TestError.network)).sut

        await sut.sendVerification()

        let error = try #require(sut.error as? TestError)
        #expect(error == .network)
    }

    @Test
    func `Sends verification after reauthentication when the delegate requires it`() async {
        let sut = makeSUT(firstResult: .reauthRequired, secondResult: .success).sut

        await sut.sendVerification()

        #expect(sut.sentEmail != nil)
    }

    @Test
    func `Shows the reauthentication error when reauthentication fails during verification`() async throws {
        let sut = makeSUT(firstResult: .reauthRequired, throwReauthError: true).sut

        await sut.sendVerification()

        let error = try #require(sut.error as? TestError)
        #expect(error == .reauth)
    }
}


// MARK: - Resend Tests
extension EmailAccountViewModelTests {
    @Test
    func `Ignores resend while the cooldown is running`() async {
        let sut = makeSUT(secondResult: .failure(TestError.network), resendCooldown: 60).sut

        await sut.sendVerification()
        await sut.resend()

        #expect(sut.error == nil)
    }

    @Test
    func `Resends verification once the cooldown has passed`() async throws {
        let sut = makeSUT(secondResult: .failure(TestError.network), resendCooldown: 0).sut

        await sut.sendVerification()
        await sut.resend()

        let error = try #require(sut.error as? TestError)
        #expect(error == .network)
    }

    @Test
    func `Resends the email change link without the password`() async throws {
        let sut = makeSUT(secondResult: .failure(TestError.network), resendCooldown: 0).sut

        await submitValidEmailChange(sut)
        await sut.resend()

        let error = try #require(sut.error as? TestError)
        #expect(error == .network)
    }

    @Test
    func `Reports seconds remaining in the cooldown`() async {
        let date = Date(timeIntervalSinceReferenceDate: 0)
        let sut = makeSUT(resendCooldown: 60, now: date).sut

        await sut.sendVerification()

        #expect(sut.secondsUntilResend(at: date.addingTimeInterval(15)) == 45)
    }
}


// MARK: - Helpers
private extension EmailAccountViewModelTests {
    func makeStatus(email: String = "tester@gmail.com", isVerified: Bool = false) -> EmailAccountStatus {
        return .init(email: email, isVerified: isVerified)
    }

    func submitValidEmailChange(_ sut: EmailAccountViewModel, newEmail: String = "new@gmail.com") async {
        sut.newEmail = newEmail
        sut.currentPassword = "password"
        await sut.submitEmailChange()
    }
}


// MARK: - Mocks
private extension EmailAccountViewModelTests {
    final class ChangeObserver: @unchecked Sendable {
        private(set) var didChange = false

        func recordChange() {
            didChange = true
        }
    }

    final class MockDelegate: EmailAccountDelegate, @unchecked Sendable {
        private let throwError: Bool
        private let store: StubResultStore
        private let accountStatus: EmailAccountStatus?
        private(set) var changedEmail: String?
        private(set) var reauthCredential: CredentialType?
        private(set) var didSendVerification = false

        init(accountStatus: EmailAccountStatus?, firstResult: AccountCredentialResult, secondResult: AccountCredentialResult, throwError: Bool) {
            self.throwError = throwError
            self.accountStatus = accountStatus
            self.store = .init(firstResult: firstResult, secondResult: secondResult)
        }

        func loadEmailAccountStatus() async throws -> EmailAccountStatus? {
            if throwError {
                throw TestError.network
            }

            return accountStatus
        }

        func sendEmailVerification() async -> AccountCredentialResult {
            didSendVerification = true
            return store.getResult()
        }

        func changeEmail(to newEmail: String) async -> AccountCredentialResult {
            changedEmail = newEmail
            return store.getResult()
        }

        func reauthenticate(with credientialType: CredentialType) async throws {
            if throwError {
                throw TestError.reauth
            }

            reauthCredential = credientialType
        }

        // MARK: - Unused
        func loadLinkedProviders() -> [AuthProvider] { [] }
    }
}


// MARK: - SUT
private extension EmailAccountViewModelTests {
    func makeSUT(
        accountStatus: EmailAccountStatus? = .init(email: "tester@gmail.com", isVerified: false),
        isStatusLoaded: Bool = true,
        firstResult: AccountCredentialResult = .success,
        secondResult: AccountCredentialResult = .success,
        throwError: Bool = false,
        throwReauthError: Bool = false,
        cancelReauth: Bool = false,
        suggestion: String? = nil,
        resendCooldown: TimeInterval = 60,
        now: Date = .now
    ) -> (sut: EmailAccountViewModel, delegate: MockDelegate, pendingStore: PendingEmailChangeStore) {
        let delegate = MockDelegate(accountStatus: accountStatus, firstResult: firstResult, secondResult: secondResult, throwError: throwError)
        let reauthenticator = MockReauthenticator(throwError: throwReauthError, cancel: cancelReauth)
        let defaults = UserDefaults(suiteName: "EmailAccountViewModelTests-\(UUID().uuidString)")!
        let pendingStore = PendingEmailChangeStore(defaults: defaults)
        var emailSuggestion: (@Sendable (String) -> String?)?

        if let suggestion {
            emailSuggestion = { @Sendable _ in suggestion }
        }
        let sut = EmailAccountViewModel(
            status: isStatusLoaded ? accountStatus : nil,
            delegate: delegate,
            reauthenticator: reauthenticator,
            pendingStore: pendingStore,
            resendCooldown: resendCooldown,
            emailSuggestion: emailSuggestion,
            now: { now },
            debugEnabled: false
        )

        return (sut, delegate, pendingStore)
    }
}
