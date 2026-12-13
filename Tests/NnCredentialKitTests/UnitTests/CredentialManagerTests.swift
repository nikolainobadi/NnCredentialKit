import Testing
@testable import NnCredentialKit

@MainActor
struct CredentialManagerTests {
    @Test(arguments: AuthProviderType.allCases)
    func `Returns nil when user cancels sign-in`(providerType: AuthProviderType) async throws {
        let sut = makeSUT()
        let result = try await sut.loadCredential(providerType)
        
        #expect(result == nil)
    }

    @Test
    func `Loads Apple credential for .apple`() async throws {
        let credential = makeAppleCredential()
        let sut = makeSUT(appleCredential: credential)
        let result = try #require(try await sut.loadCredential(.apple))

        #expect(result.id == CredentialType.apple(credential).id)
    }

    @Test
    func `Loads Google credential for .google`() async throws {
        let credential = makeGoogleCredential()
        let sut = makeSUT(googleCredential: credential)
        let result = try #require(try await sut.loadCredential(.google))

        #expect(result.id == CredentialType.google(credential).id)
    }

    @Test
    func `Loads email credential for .emailPassword`() async throws {
        let info = makeEmailInfo()
        let sut = makeSUT(info: info)
        let result = try #require(try await sut.loadCredential(.emailPassword))

        #expect(result.id == CredentialType.emailPassword(email: info.email, password: info.password).id)
    }

    @Test
    func `Throws if email password confirm does not match`() async {
        let sut = makeSUT(info: makeEmailInfo(password: "one", confirm: "two"))

        await #expect(throws: CredentialError.passwordsMustMatch) {
            _ = try await sut.loadCredential(.emailPassword)
        }
    }

    @Test(arguments: AuthProviderType.allCases)
    func `Returns nil on reauthentication cancel`(providerType: AuthProviderType) async throws {
        let linked = makeLinkedProviders()
        let sut = makeSUT(selectedProvider: makeAuthProvider(providerType))
        let result = try await sut.loadReauthCredential(linkedProviders: linked)

        #expect(result == nil)
    }

    @Test
    func `Throws when no linked providers exist`() async {
        let sut = makeSUT()
        await #expect(throws: CredentialError.emptyAuthProviders) {
            _ = try await sut.loadReauthCredential(linkedProviders: [])
        }
    }

    @Test
    func `Loads Apple credential on reauth`() async throws {
        let linked = makeLinkedProviders()
        let selected = makeAuthProvider(.apple)
        let credential = makeAppleCredential()
        let sut = makeSUT(selectedProvider: selected, appleCredential: credential)
        let result = try #require(try await sut.loadReauthCredential(linkedProviders: linked))

        #expect(result.id == CredentialType.apple(credential).id)
    }

    @Test
    func `Loads Google credential on reauth`() async throws {
        let linked = makeLinkedProviders()
        let selected = makeAuthProvider(.google)
        let credential = makeGoogleCredential()
        let sut = makeSUT(selectedProvider: selected, googleCredential: credential)
        let result = try #require(try await sut.loadReauthCredential(linkedProviders: linked))

        #expect(result.id == CredentialType.google(credential).id)
    }

    @Test
    func `Loads email credential on reauth`() async throws {
        let linked = makeLinkedProviders()
        let selected = makeAuthProvider(.emailPassword)
        let info = makeEmailInfo()
        let sut = makeSUT(password: info.password, selectedProvider: selected)
        let result = try #require(try await sut.loadReauthCredential(linkedProviders: linked))

        #expect(result.id == CredentialType.emailPassword(email: info.email, password: info.password).id)
    }
}

// MARK: - Email Suggestion Tests
extension CredentialManagerTests {
    @Test
    func `Uses the suggested email with the typed password when the user accepts it`() async throws {
        let info = makeEmailInfo(email: "tester@gmial.com", password: "secret123")
        let suggestion = "tester@gmail.com"
        let sut = makeSUT(info: info, suggestion: suggestion, acceptSuggestion: true)
        let credential = try await loadEmailCredential(sut)

        #expect(credential.email == suggestion)
        #expect(credential.password == info.password)
    }

    @Test
    func `Keeps the typed email when the user declines the suggestion`() async throws {
        let info = makeEmailInfo(email: "tester@gmial.com")
        let sut = makeSUT(info: info, suggestion: "tester@gmail.com", acceptSuggestion: false)
        let credential = try await loadEmailCredential(sut)

        #expect(credential.email == info.email)
        #expect(credential.password == info.password)
    }

    @Test
    func `Skips the suggestion when it matches the typed email apart from case`() async throws {
        let info = makeEmailInfo(email: "tester@gmail.com")
        let sut = makeSUT(info: info, suggestion: "Tester@Gmail.com", acceptSuggestion: true)
        let credential = try await loadEmailCredential(sut)

        #expect(credential.email == info.email)
    }

    @Test
    func `Throws for mismatched passwords before offering a suggestion`() async {
        let info = makeEmailInfo(email: "tester@gmial.com", password: "one", confirm: "two")
        let sut = makeSUT(info: info, suggestion: "tester@gmail.com", acceptSuggestion: true)

        await #expect(throws: CredentialError.passwordsMustMatch) {
            _ = try await sut.loadCredential(.emailPassword)
        }
    }
}

// MARK: - SUT
private extension CredentialManagerTests {
    func makeSUT(
        info: EmailSignUpInfo? = nil,
        password: String? = nil,
        selectedProvider: AuthProvider? = nil,
        appleCredential: AppleCredentialInfo? = nil,
        googleCredential: GoogleCredentialInfo? = nil,
        throwProviderError: Bool = false,
        suggestion: String? = nil,
        acceptSuggestion: Bool = false
    ) -> CredentialManager {
        let alerts = MockAlertHandler(info: info, password: password, selectedProvider: selectedProvider, acceptSuggestion: acceptSuggestion)
        let provider = MockSocialProvider(
            throwError: throwProviderError,
            appleCredential: appleCredential,
            googleCredential: googleCredential
        )
        var emailSuggestion: (@Sendable (String) -> String?)?

        if let suggestion {
            emailSuggestion = { @Sendable _ in suggestion }
        }

        return CredentialManager(alertHandler: alerts, socialCredentialProvider: provider, emailSuggestion: emailSuggestion)
    }
}

// MARK: - Helpers
private extension CredentialManagerTests {
    func loadEmailCredential(_ sut: CredentialManager) async throws -> (email: String, password: String) {
        let credential = try #require(try await sut.loadCredential(.emailPassword))

        guard case .emailPassword(let email, let password) = credential else {
            Issue.record("Expected an email/password credential, got \(credential.id)")
            throw TestError.credentialTypeProvider
        }

        return (email, password)
    }

    func makeAppleCredential() -> AppleCredentialInfo {
        .init(email: "", displayName: "", idTokenString: "", nonce: "")
    }

    func makeGoogleCredential() -> GoogleCredentialInfo {
        .init(email: "", displayName: "", tokenId: "", accessTokenId: "")
    }

    func makeEmailInfo(
        email: String = "tester@gmail.com",
        password: String = "tester",
        confirm: String? = nil
    ) -> EmailSignUpInfo {
        .init(email: email, password: password, confirm: confirm ?? password)
    }

    func makeLinkedProviders(types: [AuthProviderType] = AuthProviderType.allCases) -> [AuthProvider] {
        types.map { makeAuthProvider($0, email: "linked@\($0.rawValue).com") }
    }

    func makeAuthProvider(_ type: AuthProviderType, email: String = "") -> AuthProvider {
        .init(linkedEmail: email, type: type)
    }
}

// MARK: - Mocks
private extension CredentialManagerTests {
    final class MockAlertHandler: CredentialAlerts {
        private let info: EmailSignUpInfo?
        private let password: String?
        private let selectedProvider: AuthProvider?
        private let acceptSuggestion: Bool

        init(info: EmailSignUpInfo?, password: String?, selectedProvider: AuthProvider?, acceptSuggestion: Bool) {
            self.info = info
            self.password = password
            self.selectedProvider = selectedProvider
            self.acceptSuggestion = acceptSuggestion
        }

        func loadEmailSignUpInfo() async -> EmailSignUpInfo? { info }
        func loadPassword(_ message: String) async -> String? { password }
        func loadEmailSuggestionChoice(typedEmail: String, suggestion: String) async -> String {
            acceptSuggestion ? suggestion : typedEmail
        }
        func showReauthenticationAlert(providers: [AuthProvider], completion: @escaping (AuthProvider?) -> Void) {
            completion(selectedProvider)
        }
    }

    final class MockSocialProvider: SocialCredentialProvider {
        private let throwError: Bool
        private let appleCredential: AppleCredentialInfo?
        private let googleCredential: GoogleCredentialInfo?

        init(throwError: Bool, appleCredential: AppleCredentialInfo?, googleCredential: GoogleCredentialInfo?) {
            self.throwError = throwError
            self.appleCredential = appleCredential
            self.googleCredential = googleCredential
        }

        func loadAppleCredential() async throws -> AppleCredentialInfo? {
            if throwError { throw TestError.network }
            return appleCredential
        }

        func loadGoogleCredential() async throws -> GoogleCredentialInfo? {
            if throwError { throw TestError.network }
            return googleCredential
        }
    }
}
