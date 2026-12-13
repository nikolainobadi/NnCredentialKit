# Changelog

## [Unreleased]

## [4.0.0] - 2026-12-13
### Added
- `EmailAccountDelegate`, `EmailAccountStatus`, `EmailChangeError`, and `EmailAccountViewModel` to load the sign-in email's verification status, send verification emails, and change the sign-in email after the user verifies the new address. The kit reauthenticates with the current password through `reauthenticate(with:)` before requesting the change link and retries an email operation at most once on `.reauthRequired`
- `EmailStatusSection`, `ChangeEmailView` with a password visibility toggle, and `EmailSentView` with a spam tip, an optional sample from `EmailSampleInfo`, Open Mail, and Resend with a configurable cooldown that defaults to 60 seconds. Use `presentsSentSheet` and `onEmailSent` on `EmailStatusSection` to present your own confirmation
- `PendingEmailChangeStore` remembers the requested address for 72 hours by default. Apps can call `consume()` after detecting a sign-out to explain the email change
- Optional `emailSuggestion` closure lets users accept a typo correction or keep the address they entered in the email change form
- Optional `emailSuggestion` parameter on `AccountLinkSection` and `AccountLinkViewModel` that offers a "Did you mean …?" correction when linking email/password, keeping the typed password
- `CredentialKitAccessibilityId` identifiers for email management controls
- `EmailManagementConfig` customizes colors and lets apps set a `background` on `ChangeEmailView` and `EmailSentView`, hide Open Mail with `showsOpenMailButton: false`, or disable initial email field focus with `focusesNewEmailOnAppear: false`
- In `ChangeEmailView`, the keyboard's Next action moves from the new email field to the password field. Send dismisses the keyboard and submits the form

### Changed
- Raised the minimum deployment target to iOS 17. Update your app's deployment target before upgrading (breaking)
- `AccountLinkViewModel` now uses Swift Observation (`@Observable`). Migrate owning views from `@StateObject` to `@State`, and use `let` or `@Bindable` for views that receive it. Use Observation to track `providers` if you previously subscribed to its `@Published` publisher (breaking)

## [3.3.2] - 2026-11-28
### Changed
- Renamed the API reference plugin and skill from `NnCredentialKit` to `nn-credential-kit` and moved them to `Skills/nn-credential-kit`; update references to the old name or path (breaking)

## [3.3.1] - 2026-11-11
### Added
- `NnCredentialKit` API reference skill in `Skills/NnCredentialKit`, covering core models and delegates, authentication workflows, and Apple and Google sign-in providers

## [3.3.0] - 2026-06-06
### Added
- `debugEnabled` parameter to `AccountLinkSection`, `AccountLinkViewModel`, `SocialCredentialManager`, `AccountDeleter`, `AppleSignInService`, and `GoogleSignInService` to print credential workflow details to the console for troubleshooting (defaults to `false`)

## [3.2.0] - 2025-10-15
### Added
- `AccountLinkActionResult` enum to distinguish between successful and canceled account linking operations
- Return values to `linkAction()` methods in `AccountLinkViewModel` and `AccountLinkButtonDelegate` to enable clients to detect when users cancel authentication flows

### Changed
- `AccountLinkButtonDelegate.linkAction()` now returns `AccountLinkActionResult` (marked as `@discardableResult` for backward compatibility)
- `AccountLinkViewModel.linkAction(_:)` now returns `AccountLinkActionResult` to indicate success or user cancellation

## [3.1.0] - 2025-09-30
### Added
- `preventUnlinkingLastProvider` parameter to `AccountLinkSection` and `AccountLinkViewModel` to prevent users from unlinking their only authentication method (defaults to `true`)
- `shouldShowButton(for:)` method to `AccountLinkViewModel` for determining button visibility based on provider state

### Changed
- Renamed `AppleSignInCoordinator` to `AppleSignInService` for consistency
- Renamed `GoogleSignInHandler` to `GoogleSignInService` (old name deprecated but still available)
- Updated documentation to reflect new service naming conventions
- Reorganized Apple and Google provider code into feature-based architecture

### Removed
- `linkButtonColor` property from `AccountLinkSectionColorsConfig` (no longer used)

## [3.0.1] - 2025-01-08
### Changed
- Improved documentation in README.md

### Removed
- Package.resolved dependency lock file

## [3.0.0] - 2025-01-08
### Added
- GitHub Actions CI workflow for automated testing
- Swift 6.0 support with full concurrency compliance
- MainActor annotations for thread-safe UI operations

### Changed
- Upgraded to GoogleSignIn v8.0.0
- Migrated unit tests to Swift Testing framework
- Improved concurrency handling with Sendable conformance for delegates
- Reorganized internal file structure for better maintainability

### Removed
- MainActor annotations from some protocols for more flexible usage

## [2.1.1] - 2024-10-31
### Changed
- Reduced minimum platform requirement to iOS 16
- Lowered Swift version requirement to 5.7

## [2.1.0] - 2024-10-31
### Changed
- Updated to latest NnTestKit v1.1.0

## [2.0.1] - 2024-10-31
### Added
- New AccountLinkButtonDelegate protocol for generic LinkButton support

### Changed
- AccountLinkSection now accepts generic LinkButton views for improved error handling flexibility

### Fixed
- Access modifier on CredentialError now properly exposed

### Removed
- NnSwiftUIKit dependency - functionality refactored into the package

## [1.0.0] - 2024-10-27
### Added
- Initial release of NnCredentialKit
- Apple Sign In integration with AppleSignInCoordinator
- Google Sign In integration with GoogleSignInHandler
- AccountLinkSection SwiftUI component for authentication UI
- AccountLinkViewModel for managing authentication state
- ReauthenticationManager for secure account operations
- AccountDeleter for safe account deletion with reauthentication
- SocialCredentialManager for unified social authentication
- Comprehensive error handling with CredentialError types
- Alert handler for user-friendly error messages

[Unreleased]: https://github.com/nikolainobadi/NnCredentialKit/compare/4.0.0...HEAD
[4.0.0]: https://github.com/nikolainobadi/NnCredentialKit/compare/3.3.2...4.0.0
[3.3.2]: https://github.com/nikolainobadi/NnCredentialKit/compare/3.3.1...3.3.2
[3.3.1]: https://github.com/nikolainobadi/NnCredentialKit/compare/3.3.0...3.3.1
[3.3.0]: https://github.com/nikolainobadi/NnCredentialKit/compare/v3.2.0...v3.3.0
[3.2.0]: https://github.com/nikolainobadi/NnCredentialKit/compare/v3.1.0...v3.2.0
[3.1.0]: https://github.com/nikolainobadi/NnCredentialKit/compare/v3.0.1...v3.1.0
[3.0.1]: https://github.com/nikolainobadi/NnCredentialKit/compare/v3.0.0...v3.0.1
[3.0.0]: https://github.com/nikolainobadi/NnCredentialKit/compare/v2.1.1...v3.0.0
[2.1.1]: https://github.com/nikolainobadi/NnCredentialKit/compare/v2.1.0...v2.1.1
[2.1.0]: https://github.com/nikolainobadi/NnCredentialKit/compare/v2.0.1...v2.1.0
[2.0.1]: https://github.com/nikolainobadi/NnCredentialKit/compare/v1.0.0...v2.0.1
[1.0.0]: https://github.com/nikolainobadi/NnCredentialKit/releases/tag/v1.0.0