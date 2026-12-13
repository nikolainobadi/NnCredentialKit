# Changelog

## [Unreleased]
### Added
- Email management: `EmailAccountDelegate`, `EmailAccountStatus`, `EmailChangeError`, and `EmailAccountViewModel` to load the sign-in email's verification status, send verification emails, and change the sign-in email (verify-before-update); the kit reauthenticates with the user's current password through `reauthenticate(with:)` and retries at most once on `.reauthRequired`
- `EmailStatusSection`, `ChangeEmailView` (with password show/hide), and `EmailSentView` (spam tip, sample email from `EmailSampleInfo`, Open Mail, and Resend with a cooldown), styled through `EmailManagementConfig`
- `PendingEmailChangeStore` to remember a requested email change so apps can explain the sign-out after the user taps the link
- Optional `emailSuggestion` closure for typo suggestions in the email change form
- Optional `emailSuggestion` parameter on `AccountLinkSection` and `AccountLinkViewModel` that offers a "Did you mean …?" correction when linking email/password, keeping the typed password
- Accessibility identifiers for the email management views
- Optional `background` on `EmailManagementConfig` to fill `ChangeEmailView` and `EmailSentView` with a color or gradient
- Optional `showsOpenMailButton` on `EmailManagementConfig` (default `true`) to hide Open Mail on `EmailSentView`
- `ChangeEmailView` keyboard flow: return on the new email field moves to the password field, return on the password field sends the link, and sending dismisses the keyboard
- Optional `focusesNewEmailOnAppear` on `EmailManagementConfig` (default `true`) to focus the new email field when `ChangeEmailView` first appears

### Changed
- Raised minimum platform requirement to iOS 17 (breaking)
- `AccountLinkViewModel` now uses the Observation framework (`@Observable`) instead of `ObservableObject`; own it with `@State` instead of `@StateObject`, and pass it with `let` or `@Bindable` instead of `@ObservedObject` (breaking)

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

[Unreleased]: https://github.com/nikolainobadi/NnCredentialKit/compare/3.3.2...HEAD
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