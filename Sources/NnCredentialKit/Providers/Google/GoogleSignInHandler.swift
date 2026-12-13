import UIKit

@MainActor
@available(*, deprecated, message: "Use GoogleSignInService directly instead")
public enum GoogleSignInHandler {
    /// Returns `nil` if the user cancels.
    @available(*, deprecated, message: "Use GoogleSignInService(viewController:).signIn() instead")
    public static func signIn(rootVC: UIViewController?) async throws -> GoogleCredentialInfo? {
        return try await GoogleSignInService(viewController: rootVC).signIn()
    }
}
