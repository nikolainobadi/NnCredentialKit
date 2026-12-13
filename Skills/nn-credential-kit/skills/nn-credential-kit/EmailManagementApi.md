# Email Management API

Email verification status, verification emails, and sign-in email change (verify-before-update), with ready-made SwiftUI views.

---

## Protocol: EmailAccountDelegate

Email operations for an email/password account. Extends `ReauthenticationDelegate`.

```swift
public protocol EmailAccountDelegate: ReauthenticationDelegate
```

### Methods

| Method | Returns | Description |
|--------|---------|-------------|
| `loadEmailAccountStatus() async throws` | `EmailAccountStatus?` | Refresh the user first (Firebase `reload()`), then read the sign-in email and whether it is verified. Return `nil` when the account has no email/password provider |
| `sendEmailVerification() async` | `AccountCredentialResult` | Sends a verification email to the current address |
| `changeEmail(to newEmail: String) async` | `AccountCredentialResult` | Sends a verify-before-update link to `newEmail`. Before the initial send, the kit calls `reauthenticate(with:)` with the current email and password. A resend can call this method directly. Return `.reauthRequired` if recent login is needed |

### Firebase Recipe

This extension uses your app's `handleAuthOperation` to map `AuthErrorCode.requiresRecentLogin` to `.reauthRequired` and other errors to `.failure`. Supply a throwing `requireCurrentUser()` helper that returns the signed-in Firebase user so a missing session produces a failure.

```swift
import FirebaseAuth
import NnCredentialKit

extension FirebaseAuthManager: EmailAccountDelegate {
    func loadEmailAccountStatus() async throws -> EmailAccountStatus? {
        guard let user = Auth.auth().currentUser else {
            return nil
        }

        try await user.reload()
        guard let refreshedUser = Auth.auth().currentUser,
              refreshedUser.uid == user.uid,
              refreshedUser.providerData.contains(where: { $0.providerID == EmailAuthProviderID }),
              let email = refreshedUser.email else {
            return nil
        }

        return .init(email: email, isVerified: refreshedUser.isEmailVerified)
    }

    func sendEmailVerification() async -> AccountCredentialResult {
        await handleAuthOperation {
            let user = try self.requireCurrentUser()
            try await user.sendEmailVerification()
        }
    }

    func changeEmail(to newEmail: String) async -> AccountCredentialResult {
        await handleAuthOperation {
            let user = try self.requireCurrentUser()
            try await user.sendEmailVerification(beforeUpdatingEmail: newEmail)
        }
    }
}
```

Implement the inherited requirements in `CoreApi.md`. In `reauthenticate(with:)`, handle `.emailPassword` by creating an `EmailAuthProvider.credential(withEmail:password:)` and reauthenticating the current user. The views show `localizedDescription` for errors from your delegate.

### After the Link Is Tapped

The app handles session revocation and sign-out after the user confirms the new email. Call `PendingEmailChangeStore().consume()` when handling the revoked session to retrieve the requested address. The store records a successful send, so confirm the new address through your auth layer before presenting it as the current sign-in email.

---

## Struct: EmailAccountStatus

```swift
public struct EmailAccountStatus: Sendable, Equatable
```

| Property | Type | Description |
|----------|------|-------------|
| `email` | `String` | The current sign-in email |
| `isVerified` | `Bool` | Whether the email is verified |

`init(email: String, isVerified: Bool)`

---

## Enum: EmailChangeError

Errors raised by the kit itself. Server-side errors come from the delegate.

```swift
public enum EmailChangeError: Error, Equatable
```

| Case | Description |
|------|-------------|
| `emptyEmail` | New email is empty after trimming |
| `invalidEmail` | New email fails the format check |
| `sameEmail` | New email matches the current one (case-insensitive) |
| `emptyPassword` | Current password is empty |
| `noEmailAccount` | No email/password provider, or status not loaded |
| `reauthenticationStillRequired` | The delegate returned `.reauthRequired` again after one reauthentication |

`message: String` returns a user-facing message for each case.

---

## Class: EmailAccountViewModel

```swift
@MainActor
@Observable
public final class EmailAccountViewModel
```

### Initialization

| Initializer | Description |
|-------------|-------------|
| `convenience init(delegate: EmailAccountDelegate, pendingStore: PendingEmailChangeStore = .init(), resendCooldown: TimeInterval = 60, emailSuggestion: (@Sendable (String) -> String?)? = nil, debugEnabled: Bool = false)` | Production initializer; uses the kit's reauthentication flow with empty Apple scopes |

### Properties

| Property | Type | Description |
|----------|------|-------------|
| `status` | `EmailAccountStatus?` | Read-only; set by `refreshStatus()` |
| `hasLoadedStatus` | `Bool` | Read-only; `true` once `refreshStatus()` has finished |
| `newEmail` | `String` | Bound to the new email field |
| `currentPassword` | `String` | Bound to the password field; cleared after a successful send |
| `isShowingChangeEmail` | `Bool` | Drives the change form sheet in `EmailStatusSection` |
| `sentEmail` | `EmailSentKind?` | Set after an email is sent; drives `EmailSentView` |
| `pendingNewEmail` | `String?` | Read-only; last address a change link was sent to |
| `emailSuggestion` | `String?` | A typo correction to offer; set to `nil` to dismiss |
| `error` | `Error?` | Last error; set to `nil` to dismiss |
| `errorMessage` | `String?` | `EmailChangeError.message` or `localizedDescription` |
| `isSubmitting` | `Bool` | Read-only; `true` while a request runs |
| `resendAvailableAt` | `Date?` | Read-only; end of the resend cooldown |
| `isResendAvailable` | `Bool` | `true` when no cooldown time remains. Also check that `sentEmail` is present before offering Resend |

### Methods

| Method | Description |
|--------|-------------|
| `refreshStatus() async` | Loads the status from the delegate |
| `sendVerification() async` | Requires loaded email status. On success, sets `sentEmail` to `.verification(email:)` |
| `startChangingEmail()` | Clears the form and sets `isShowingChangeEmail` |
| `submitEmailChange() async` | Validates, offers a suggestion if any, reauthenticates with the password, sends the change link, saves the pending email, sets `sentEmail = .emailChange` |
| `acceptSuggestion(_ suggestion: String) async` | Uses the suggestion and submits |
| `keepTypedEmail() async` | Submits the typed email; that input is not prompted again |
| `resend() async` | Requires `sentEmail` and an elapsed cooldown. For an email change, reuses the requested address without prompting for the form password. A `.reauthRequired` response still triggers the standard reauthentication flow |
| `finishEmailSent()` | Clears `sentEmail`; after a change, also clears `isShowingChangeEmail` |
| `secondsUntilResend(at: Date) -> Int` | Whole seconds left in the cooldown |

### Behavior Notes

- **Read `error` or `errorMessage` after an action.** The view model stores failures and ignores `CredentialError.cancelled`. Set `error` to `nil` when dismissing an error in custom UI.
- **One retry.** On `.reauthRequired` the kit reauthenticates and retries once; a second `.reauthRequired` sets `EmailChangeError.reauthenticationStillRequired`. (`AccountDeleter` and `AccountLinkViewModel` do not have this limit.)
- **Validation order:** `noEmailAccount`, `emptyEmail`, `invalidEmail`, `sameEmail`, `emptyPassword`. The delegate is not contacted when validation fails or a suggestion is offered.

---

## Struct: PendingEmailChangeStore

```swift
public struct PendingEmailChangeStore: @unchecked Sendable
```

| API | Description |
|-----|-------------|
| `init(defaults: UserDefaults = .standard, maxAge: TimeInterval = 60 * 60 * 72, keyPrefix: String = "NnCredentialKit")` | Defaults to 72 hours. Keys are `"<prefix>.pendingEmailChange"` and `"<prefix>.pendingEmailChangeDate"` |
| `save(_ email: String, date: Date = .now)` | Stores the pending email, replacing any earlier one. The view model calls this |
| `consume(now: Date = .now) -> String?` | Returns the email if saved within `maxAge`; **always clears** |

If you customize the store, use the same instance or configuration when constructing the view model and consuming the pending address.

---

## Enum: EmailSentKind

```swift
public enum EmailSentKind: Sendable, Hashable, Identifiable
```

| Case / Property | Description |
|-----------------|-------------|
| `.verification(email:)` | A verification email to the current address |
| `.emailChange(newEmail:)` | A change link to the new address |
| `email` | The address the email went to |
| `isEmailChange` | Whether this is `.emailChange` |

---

## Struct: EmailSampleInfo

Supply `EmailSampleInfo` to show the sample card on `EmailSentView`. Use details that match the app's email templates. Omitting it hides the card.

```swift
EmailSampleInfo(
    senderName: "MyApp",
    senderAddress: "noreply@myapp.firebaseapp.com",
    verification: .init(subject: "Verify your email for MyApp", previewText: "Follow this link…", buttonText: "Verify email"),
    emailChange: .init(subject: "Verify your new email for MyApp", previewText: "Follow this link…", buttonText: "Verify new email")
)
```

The two templates differ in Firebase, so each has its own `Template` (`subject`, `previewText`, `buttonText`).

---

## Struct: EmailManagementConfig

Styling and display options: `tintColor` (`.accentColor`), `emailColor` (`.primary`), `secondaryTextColor` (`.secondary`), `verifiedColor` (`.green`), `unverifiedColor` (`.orange`), and `background` (`AnyShapeStyle?`, `nil`). `background` fills `ChangeEmailView` and `EmailSentView` (hiding the form's system background); pass a color or `AnyShapeStyle(LinearGradient(...))`. `nil` keeps the system background. `showsOpenMailButton` (`true`) controls the Open Mail button on `EmailSentView`. `focusesNewEmailOnAppear` (`true`) focuses the new email field when `ChangeEmailView` first appears.

---

## Views

| View | Initializer | Description |
|------|-------------|-------------|
| `EmailStatusSection` | `init(delegate:config:sampleInfo:pendingStore:emailSuggestion:presentsSentSheet:onEmailSent:debugEnabled:)` or `init(viewModel:config:sampleInfo:presentsSentSheet:onEmailSent:)` | Loads email status when first shown. When status is present, shows the address, verification badge, Change Email, and Verify Email for unverified addresses. Refreshes on app activation while the status row is visible |
| `ChangeEmailView` | `init(viewModel:config:sampleInfo:presentsSentSheet:onEmailSent:)` | Form with current email, new email, password with show/hide, Send Link; typo-suggestion and error alerts. Return moves from new email to password, return on password sends, and sending dismisses the keyboard. Pushes `EmailSentView` after the link is sent, so place it in a `NavigationStack` |
| `EmailSentView` | `init(kind:viewModel:sampleInfo:config:)` | Address, spam tip, sample card, Open Mail (`message://`, hidden when `config.showsOpenMailButton` is `false`), Resend with countdown, Done; back button hidden. Needs a `NavigationStack` around it (pushed inside the change-email sheet; in its own sheet after Verify) |

- Own the observable view model with `@State` and pass it to `EmailStatusSection(viewModel:)` when the app needs to call `refreshStatus()` itself. Refresh explicitly after linking an email provider if the section previously loaded with no email account and has no status row.
- `presentsSentSheet: false` skips the kit's Email Sent screen (the Verify sheet and the push after an email change). Show your own from `onEmailSent`, then call `finishEmailSent()`.
- To present `ChangeEmailView` yourself, load email status first and call `startChangingEmail()` to reset the form. Use `isShowingChangeEmail` to drive presentation and dismissal. Present `EmailSentView` using the same view model and its `sentEmail` so Resend and Done operate on the active send.

### Usage Example

```swift
import NnCredentialKit
import SwiftUI

struct EmailSettingsView: View {
    let delegate: EmailAccountDelegate

    var body: some View {
        List {
            EmailStatusSection(delegate: delegate)
        }
    }
}
```

Pass `emailSuggestion` if your app supplies a typo checker. Return a corrected address or `nil` to use the typed address.

### Accessibility IDs

`emailStatusLabel`, `verifyEmailButton`, `changeEmailButton`, `newEmailField`, `currentPasswordField`, `togglePasswordVisibilityButton`, `submitEmailChangeButton`, `emailSuggestionAcceptButton`, `emailSuggestionKeepButton`, `emailSentDoneButton`, `emailSentResendButton`, `emailSentOpenMailButton` (raw values match the case names).
