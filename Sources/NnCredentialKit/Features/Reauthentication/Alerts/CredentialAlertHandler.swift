import UIKit
import NnCredentialKitAccessibility

@MainActor
final class CredentialAlertHandler {
    func getTopVC() -> UIViewController? {
        return UIApplication.shared.getTopViewController()
    }
}

// MARK: - Alerts
extension CredentialAlertHandler: CredentialAlerts {
    /// Returns `nil` if the user cancels.
    func loadEmailSignUpInfo() async -> EmailSignUpInfo? {
        return await withCheckedContinuation { continuation in
            showEmailPasswordAlert("Please enter your new email and password.") { info in
                continuation.resume(returning: info)
            }
        }
    }

    /// Returns `nil` if the user cancels.
    func loadPassword(_ message: String) async -> String? {
        return await withCheckedContinuation { continuation in
            showPasswordAlert(message) { password in
                continuation.resume(returning: password)
            }
        }
    }

    /// Asks whether to use a suggested correction for the typed email. Returns the chosen email.
    func loadEmailSuggestionChoice(typedEmail: String, suggestion: String) async -> String {
        return await withCheckedContinuation { continuation in
            let alertController = UIAlertController(title: "Check Your Email", message: "Did you mean \(suggestion)?", preferredStyle: .alert)
            alertController.addAction(UIAlertAction(title: "Use Suggestion", style: .default) { _ in
                continuation.resume(returning: suggestion)
            })
            alertController.addAction(UIAlertAction(title: "Keep as Typed", style: .cancel) { _ in
                continuation.resume(returning: typedEmail)
            })
            alertController.presentOnTopVC()
        }
    }

    /// Offers one button per provider, or a single OK for one provider. Completes with `nil` on cancel.
    func showReauthenticationAlert(providers: [AuthProvider], completion: @escaping (AuthProvider?) -> Void) {
        let hasMultipleProviders = providers.count > 1
        let message = hasMultipleProviders ? "" : "This is a sensitive action. In order to proceed, you must reauthenticate your account."
        let alertController = UIAlertController(title: "Re-Authenticate", message: message, preferredStyle: .alert)

        if hasMultipleProviders {
            for provider in providers {
                let action = UIAlertAction(title: provider.name, style: .default) { _ in
                    completion(provider)
                }
                alertController.addAction(action)
            }
        } else {
            let okAction = UIAlertAction(title: "OK", style: .default) { _ in
                completion(providers.first)
            }
            alertController.addAction(okAction)
        }

        let cancelAction = UIAlertAction(title: "Cancel", style: .cancel) { _ in
            completion(nil)
        }
        alertController.addAction(cancelAction)
        alertController.presentOnTopVC()
    }
}

// MARK: - Private Methods
private extension CredentialAlertHandler {
    /// Completes with `nil` on cancel or an empty password.
    func showPasswordAlert(_ message: String, completion: @escaping (String?) -> Void) {
        let alertController = UIAlertController(title: "Re-Authenticate", message: message, preferredStyle: .alert)
        alertController.addTextField { textField in
            textField.configureForPassword(isConfirm: false, accessId: .reauthPasswordField)
        }
        alertController.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            guard let password = alertController.textFields?[0].text, !password.isEmpty else {
                completion(nil)
                return
            }
            completion(password)
        })
        alertController.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
            completion(nil)
        })
        alertController.presentOnTopVC()
    }

    func showEmailPasswordAlert(_ message: String, completion: @escaping (EmailSignUpInfo?) -> Void) {
        let alertController = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alertController.addTextField { textField in
            textField.configureForEmail()
        }
        alertController.addTextField { textField in
            textField.configureForPassword(isConfirm: false, accessId: .passwordField)
        }
        alertController.addTextField { textField in
            textField.configureForPassword(isConfirm: true, accessId: .confirmField)
        }
        alertController.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            if let email = alertController.textFields?[0].text,
               let password = alertController.textFields?[1].text,
               let confirmPassword = alertController.textFields?[2].text {
                completion(.init(email: email, password: password, confirm: confirmPassword))
            } else {
                completion(nil)
            }
        })
        alertController.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
            completion(nil)
        })
        alertController.presentOnTopVC()
    }
}

// MARK: - Extension Dependencies
fileprivate extension UITextField {
    func configureForEmail() {
        placeholder = "Email"
        keyboardType = .emailAddress
        autocorrectionType = .no
        autocapitalizationType = .none
        accessibilityIdentifier = CredentialKitAccessibilityId.emailField.rawValue
    }
    
    func configureForPassword(isConfirm: Bool, accessId: CredentialKitAccessibilityId) {
        placeholder = "\(isConfirm ? "Confirm " : "")Password"
        autocorrectionType = .no
        autocapitalizationType = .none
        accessibilityIdentifier = accessId.rawValue
    }
}

fileprivate extension UIAlertController {
    /// Presents from the top-most presented view controller.
    func presentOnTopVC(animated: Bool = true, completion: (() -> Void)? = nil) {
        if var topController = UIApplication.shared.getTopViewController() {
            while let presentedViewController = topController.presentedViewController {
                topController = presentedViewController
            }
            topController.present(self, animated: animated, completion: completion)
        }
    }
}
