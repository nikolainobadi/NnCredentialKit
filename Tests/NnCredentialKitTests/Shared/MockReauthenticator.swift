@testable import NnCredentialKit

final class MockReauthenticator: Reauthenticator {
    private let throwError: Bool
    private let cancel: Bool

    init(throwError: Bool, cancel: Bool = false) {
        self.throwError = throwError
        self.cancel = cancel
    }

    func start(actionAfterReauth: @escaping () async throws -> Void) async throws {
        if cancel { throw CredentialError.cancelled }
        if throwError { throw TestError.reauth }

        try await actionAfterReauth()
    }
}
