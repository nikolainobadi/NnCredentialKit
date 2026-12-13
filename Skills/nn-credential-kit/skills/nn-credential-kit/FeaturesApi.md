# Features API

Account linking UI components, account deletion service, and social credential management.

---

## Class: AccountLinkViewModel

Observable view model managing account provider linking/unlinking with automatic reauthentication.

```swift
@MainActor
@Observable
public final class AccountLinkViewModel
```

### Initialization

| Initializer | Description |
|-------------|-------------|
| `convenience init(delegate: AccountLinkDelegate, appleSignInScopes: [ASAuthorization.Scope], preventUnlinkingLastProvider: Bool = false, emailSuggestion: (@Sendable (String) -> String?)? = nil, debugEnabled: Bool = false)` | Production initializer — creates internal `CredentialManager` and `ReauthenticationManager`. `emailSuggestion` returns a corrected address for a likely typo in the email entered when linking email/password; when it differs from the typed email (ignoring case), a "Did you mean …?" alert offers **Use Suggestion** or **Keep as Typed**, and the typed password carries through either way |

### Properties

| Property | Type | Description |
|----------|------|-------------|
| `providers` | `[AuthProvider]` | Observable array of all providers with their linked status |
| `preventUnlinkingLastProvider` | `Bool` | When true, hides the unlink button for the last linked provider |

### Methods

| Method | Returns | Description |
|--------|---------|-------------|
| `loadProviders()` | `Void` | Synchronously refreshes `providers` from `delegate.loadSupportedProviders()` |
| `shouldShowButton(for provider: AuthProvider)` | `Bool` | Whether to show the link/unlink button for this provider |
| `@discardableResult linkAction(_ provider: AuthProvider) async throws` | `AccountLinkActionResult` | Links or unlinks the provider based on current linked state |

### Usage Example

```swift
let viewModel = AccountLinkViewModel(
    delegate: firebaseAuthManager,
    appleSignInScopes: [.email, .fullName],
    preventUnlinkingLastProvider: true
)
viewModel.loadProviders()
```

### Internal Flow

- `linkAction(_:)` dispatches to `linkAccount` (unlinked providers) or `unlinkAccount` (linked providers)
- On link: fetches credential via `CredentialManager`, then calls `delegate.linkProvider(with:)`. Returns `.canceled` if user dismisses credential UI
- On unlink: guards that at least 2 providers are linked (throws `CredentialError.cannotUnlinkOnlyProvider` if not), then calls `delegate.unlinkProvider(_:)`
- On `.reauthRequired`: reauthenticates and retries with the **same credential** (no re-fetch)
- The view model reloads providers after `.success` or `.canceled`. A thrown error exits before the refresh.

### Custom UI Example

```swift
import AuthenticationServices
import NnCredentialKit
import SwiftUI

@MainActor
struct SignInMethodsView: View {
    @State private var viewModel: AccountLinkViewModel
    @State private var errorMessage: String?

    init(delegate: AccountLinkDelegate) {
        _viewModel = State(initialValue: AccountLinkViewModel(
            delegate: delegate,
            appleSignInScopes: [.email, .fullName],
            preventUnlinkingLastProvider: true
        ))
    }

    var body: some View {
        List {
            ForEach(viewModel.providers, id: \.type) { provider in
                HStack {
                    Text(provider.type.rawValue)
                    if viewModel.shouldShowButton(for: provider) {
                        Button(provider.linkedEmail.isEmpty ? "Link" : "Unlink") {
                            Task {
                                do {
                                    try await viewModel.linkAction(provider)
                                    errorMessage = nil
                                } catch CredentialError.cancelled {
                                    errorMessage = nil
                                } catch {
                                    errorMessage = error.localizedDescription
                                }
                            }
                        }
                    }
                }
            }
            if let errorMessage {
                Text(errorMessage)
            }
        }
        .onAppear { viewModel.loadProviders() }
    }
}
```

`AccountLinkViewModel` uses the Observation framework. Own it with `@State`. Pass it to a child view with a plain `let` or use `@Bindable` when the child needs bindings.

### Default Mismatch Warning

`AccountLinkSection.init` defaults `preventUnlinkingLastProvider` to `true`. The view model defaults to `false`. Pass `true` explicitly to hide the last provider's unlink button in custom UI. An attempt to unlink the last provider throws `CredentialError.cannotUnlinkOnlyProvider` with either setting.

---

## Struct: AccountLinkSection

SwiftUI view displaying a list of authentication providers with link/unlink buttons.

```swift
public struct AccountLinkSection<LinkButton: View>: View
```

### Initialization

| Initializer | Description |
|-------------|-------------|
| `init(config: AccountLinkSectionColorsConfig, delegate: AccountLinkDelegate, appleSignInScopes: [ASAuthorization.Scope], preventUnlinkingLastProvider: Bool = true, emailSuggestion: (@Sendable (String) -> String?)? = nil, debugEnabled: Bool = false, @ViewBuilder linkButton: @escaping (AccountLinkButtonDelegate) -> LinkButton)` | Creates the section with custom link button UI; `emailSuggestion` works as on `AccountLinkViewModel` |

### Usage Example

```swift
AccountLinkSection(
    config: AccountLinkSectionColorsConfig(),
    delegate: firebaseAuthManager,
    appleSignInScopes: [.email, .fullName]
) { buttonDelegate in
    Button(buttonDelegate.buttonText) {
        Task { try await buttonDelegate.linkAction() }
    }
}
```

---

## Struct: AccountLinkSectionColorsConfig

Color configuration for the `AccountLinkSection` view.

```swift
public struct AccountLinkSectionColorsConfig
```

### Initialization

| Initializer | Description |
|-------------|-------------|
| `init(providerNameColor: Color = .primary, emailColor: Color = .secondary)` | Creates color config with optional overrides |

### Properties

| Property | Type | Description |
|----------|------|-------------|
| `providerNameColor` | `Color` | Color for provider name labels (default: `.primary`) |
| `emailColor` | `Color` | Color for linked email text (default: `.secondary`) |

---

## Class: AccountDeleter

Handles account deletion with automatic reauthentication when Firebase requires recent login.

```swift
@MainActor
public final class AccountDeleter
```

### Initialization

| Initializer | Description |
|-------------|-------------|
| `convenience init(delegate: DeleteAccountDelegate, debugEnabled: Bool = false)` | Production initializer — uses empty Apple scopes for reauthentication |

### Methods

| Method | Returns | Description |
|--------|---------|-------------|
| `deleteAccount() async throws` | `Void` | Deletes the account, handling reauthentication automatically |

### Usage Example

```swift
let deleter = AccountDeleter(delegate: firebaseAuthManager)
try await deleter.deleteAccount()
```

### Internal Flow

1. Calls `delegate.deleteAccount()` and switches on the result
2. On `.success`: returns immediately
3. On `.failure(error)`: re-throws the error
4. On `.reauthRequired`: triggers reauthentication flow, then **recursively** calls `deleteAccount()` again

### Apple Scopes Warning

The convenience `init(delegate:)` creates a `CredentialManager(appleSignInScopes: [])` — Apple Sign-In during account-deletion reauthentication requests **no scopes** (no email, no full name). This is intentional for reauthentication but means you cannot use this initializer if you need scopes during the reauth Apple Sign-In.

---

## Class: SocialCredentialManager

Manages loading social sign-in credentials from Apple and Google providers.

```swift
@MainActor
public final class SocialCredentialManager
```

### Initialization

| Initializer | Description |
|-------------|-------------|
| `init(appleSignInScopes: [ASAuthorization.Scope], debugEnabled: Bool = false)` | Creates manager with specified Apple Sign-In scopes |

### Methods

| Method | Returns | Description |
|--------|---------|-------------|
| `loadAppleCredential() async throws` | `AppleCredentialInfo?` | Initiates Apple Sign-In; returns nil on cancellation |
| `loadGoogleCredential() async throws` | `GoogleCredentialInfo?` | Initiates Google Sign-In; returns nil on cancellation |

### Google Sign-In Silent Nil

`loadGoogleCredential()` gets the top view controller via `UIApplication.shared.getTopViewController()`. If no foreground key window exists (e.g., called during app transition), the view controller is `nil` and Google Sign-In silently returns `nil` — indistinguishable from user cancellation.

---

## Reauthentication Flow

The full delegation chain when reauthentication is triggered:

```
AccountDeleter.deleteAccount() / AccountLinkViewModel.linkAction()
  └─► delegate method returns .reauthRequired
      └─► ReauthenticationManager.start(actionAfterReauth:)
            ├─► delegate.loadLinkedProviders() → filters to linked only
            ├─► CredentialManager.loadReauthCredential(linkedProviders:)
            │     ├─► CredentialAlertHandler.showReauthenticationAlert(...)
            │     └─► Per selected provider:
            │           ├─ .apple  → AppleSignInService.createAppleTokenInfo()
            │           ├─ .google → GoogleSignInService.signIn()
            │           └─ .emailPassword → CredentialAlertHandler.loadPassword(...)
            ├─► delegate.reauthenticate(with: credential)
            └─► actionAfterReauth() → retries original operation
```

---

## Debug Logging

The workflow initializers below accept `debugEnabled: Bool = false`. When `true`, workflow details print to the console prefixed with `[NnCredentialKit]`, and the flag is passed through to the components they create.

```swift
AccountLinkSection(config: .init(), delegate: delegate, appleSignInScopes: [.email], debugEnabled: true) { ... }
AccountDeleter(delegate: delegate, debugEnabled: true)
SocialCredentialManager(appleSignInScopes: [.email], debugEnabled: true)
```

Log messages cover workflow steps, cancellations, and failures. Keep sensitive values out of delegate error descriptions because those descriptions can appear in the console.

---

## Best Practices

- **Use `AccountLinkSection` for standard UI** — It wires up `AccountLinkViewModel` internally. Use the ViewModel directly only when building fully custom UI.
- **Set `preventUnlinkingLastProvider: true` in custom UI** — Use `shouldShowButton(for:)` to hide the unlink button for the only linked provider. `AccountLinkSection` does this by default.
- **Handle errors from `linkAction`** — While `.canceled` is a normal return value, thrown errors (network failures, `CredentialError.cannotUnlinkOnlyProvider`) need UI treatment.
- **`AccountDeleter` is one-shot** — Create a new instance for each deletion attempt. The convenience init is sufficient for most cases.
- **Reauthentication retries with same credential** — After reauthentication, the linking flow retries with the originally-fetched credential (no re-fetch). If the credential expires quickly, this is safe because reauthentication just established a fresh session.
