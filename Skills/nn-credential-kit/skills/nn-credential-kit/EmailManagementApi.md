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
| `loadEmailAccountStatus() async throws` | `EmailAccountStatus?` | The sign-in email and whether it is verified; `nil` when the account has no email/password provider. **Refresh the user first** (Firebase `reload()`), or `isVerified` stays stale |
| `sendEmailVerification() async` | `AccountCredentialResult` | Sends a verification email to the current address |
| `changeEmail(to newEmail: String) async` | `AccountCredentialResult` | Sends a verify-before-update link to `newEmail`. Takes **no password**: the kit has already called `reauthenticate(with: .emailPassword(email: currentEmail, password:))` |

### Firebase Recipe

```swift
extension FirebaseAuthManager: EmailAccountDelegate {
    func loadEmailAccountStatus() async throws -> EmailAccountStatus? {
        guard let user = Auth.auth().currentUser, let email = user.email,
              user.providerData.contains(where: { $0.providerID == EmailAuthProviderID }) else {
            return nil
        }

        try await user.reload()
        return .init(email: email, isVerified: Auth.auth().currentUser?.isEmailVerified ?? false)
    }

    func sendEmailVerification() async -> AccountCredentialResult {
        await handleAuthOperation { try await Auth.auth().currentUser?.sendEmailVerification() }
    }

    func changeEmail(to newEmail: String) async -> AccountCredentialResult {
        await handleAuthOperation { try await Auth.auth().currentUser?.sendEmailVerification(beforeUpdatingEmail: newEmail) }
    }

    // reauthenticate(with:) must handle .emailPassword:
    // let credential = EmailAuthProvider.credential(withEmail: email, password: password)
    // try await Auth.auth().currentUser?.reauthenticate(with: credential)
}
```

`handleAuthOperation` maps `AuthErrorCode.requiresRecentLogin` to `.reauthRequired` (see `CoreApi.md`). Return displayable errors from `.failure` and from `reauthenticate(with:)` (wrong password, email already in use): the views show `localizedDescription`.

### After the Link Is Tapped

Firebase revokes the session once the user confirms the new email. The kit does **not** detect this. The app must notice the revoked session, sign out, and may call `PendingEmailChangeStore().consume()` to explain it ("Your sign-in email is now …").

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
| `isResendAvailable` | `Bool` | Whether the cooldown has passed |

### Methods

| Method | Description |
|--------|-------------|
| `refreshStatus() async` | Loads the status from the delegate |
| `sendVerification() async` | Sends a verification email; sets `sentEmail = .verification` |
| `startChangingEmail()` | Clears the form and sets `isShowingChangeEmail` |
| `submitEmailChange() async` | Validates, offers a suggestion if any, reauthenticates with the password, sends the change link, saves the pending email, sets `sentEmail = .emailChange` |
| `acceptSuggestion(_ suggestion: String) async` | Uses the suggestion and submits |
| `keepTypedEmail() async` | Submits the typed email; that input is not prompted again |
| `resend() async` | Re-sends the last email after the cooldown; the change resend needs no password |
| `finishEmailSent()` | Clears `sentEmail`; after a change, also clears `isShowingChangeEmail` |
| `secondsUntilResend(at: Date) -> Int` | Whole seconds left in the cooldown |

### Behavior Notes

- **Errors are stored, not thrown.** Every action sets `error` on failure. `CredentialError.cancelled` (user cancelled reauthentication) is ignored.
- **One retry.** On `.reauthRequired` the kit reauthenticates and retries once; a second `.reauthRequired` sets `EmailChangeError.reauthenticationStillRequired`. (`AccountDeleter` and `AccountLinkViewModel` do not have this limit.)
- **Validation order:** `noEmailAccount`, `emptyEmail`, `invalidEmail`, `sameEmail`, `emptyPassword`. The delegate is not contacted when validation fails or a suggestion is offered.

---

## Struct: PendingEmailChangeStore

```swift
public struct PendingEmailChangeStore: @unchecked Sendable
```

| API | Description |
|-----|-------------|
| `init(defaults: UserDefaults = .standard, maxAge: TimeInterval = 72h, keyPrefix: String = "NnCredentialKit")` | Keys are `"<prefix>.pendingEmailChange"` and `"<prefix>.pendingEmailChangeDate"` |
| `save(_ email: String, date: Date = .now)` | Stores the pending email, replacing any earlier one. The view model calls this |
| `consume(now: Date = .now) -> String?` | Returns the email if saved within `maxAge`; **always clears** |

Pass the same `defaults` and `keyPrefix` to the view model's store and the one the app reads from.

---

## Enum: EmailSentKind

```swift
public enum EmailSentKind: Sendable, Equatable, Identifiable
```

| Case / Property | Description |
|-----------------|-------------|
| `.verification(email:)` | A verification email to the current address |
| `.emailChange(newEmail:)` | A change link to the new address |
| `email` | The address the email went to |
| `isEmailChange` | Whether this is `.emailChange` |

---

## Struct: EmailSampleInfo

What the app's emails look like, for the sample card on `EmailSentView`. Must match the app's email templates.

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
| `EmailStatusSection` | `init(delegate:config:sampleInfo:pendingStore:emailSuggestion:presentsSentSheet:onEmailSent:debugEnabled:)` or `init(viewModel:config:sampleInfo:presentsSentSheet:onEmailSent:)` | `List` section: email, Verified/Not verified, Verify, Change. Loads when first shown, refreshes when the app becomes active, presents `ChangeEmailView` and `EmailSentView`. Shows nothing for accounts without an email provider |
| `ChangeEmailView` | `init(viewModel:config:sampleInfo:presentsSentSheet:onEmailSent:)` | Form with current email, new email, password with show/hide, Send Link; typo-suggestion and error alerts. Return moves from new email to password, return on password sends, and sending dismisses the keyboard. Pushes `EmailSentView` after the link is sent, so place it in a `NavigationStack` |
| `EmailSentView` | `init(kind:viewModel:sampleInfo:config:)` | Address, spam tip, sample card, Open Mail (`message://`, hidden when `config.showsOpenMailButton` is `false`), Resend with countdown, Done; back button hidden. Needs a `NavigationStack` around it (pushed inside the change-email sheet; in its own sheet after Verify) |

- Use `init(viewModel:)` on `EmailStatusSection` when the app needs to call `refreshStatus()` itself, for example after linking an email provider with `AccountLinkSection`.
- `presentsSentSheet: false` skips the kit's Email Sent screen (the Verify sheet and the push after an email change). Show your own from `onEmailSent`, then call `finishEmailSent()`.
- `ChangeEmailView` used outside `EmailStatusSection`: dismiss it when `isShowingChangeEmail` becomes `false`.

### Usage Example

```swift
List {
    EmailStatusSection(
        delegate: firebaseAuthManager,
        sampleInfo: sampleInfo,
        emailSuggestion: { NnEmailTypoChecker().suggestion(for: $0) }
    )
}
```

### Accessibility IDs

`emailStatusLabel`, `verifyEmailButton`, `changeEmailButton`, `newEmailField`, `currentPasswordField`, `togglePasswordVisibilityButton`, `submitEmailChangeButton`, `emailSuggestionAcceptButton`, `emailSuggestionKeepButton`, `emailSentDoneButton`, `emailSentResendButton`, `emailSentOpenMailButton` (raw values match the case names).
