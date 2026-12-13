# NnCredentialKit

![Unit Tests](https://github.com/nikolainobadi/NnCredentialKit/actions/workflows/ci.yml/badge.svg)
![Swift](https://badgen.net/badge/swift/6.0%2B/purple)
![Platform](https://badgen.net/badge/platform/iOS%2017+/blue)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

NnCredentialKit is a comprehensive Swift package designed to handle user authentication workflows, including email/password sign-up, social login ([Apple Sign-In](https://developer.apple.com/documentation/authenticationservices), [Google Sign-In](https://developers.google.com/identity/sign-in/ios)), and account linking. This package streamlines the process of managing credentials, reauthentication, and account deletion.

## Table of Contents

- [Features](#features)
- [Installation](#installation)
- [Usage](#usage)
  - [Social Sign-In](#social-sign-in)
  - [Account Linking](#account-linking)
  - [Email Management](#email-management)
  - [Firebase Integration Notes](#firebase-integration-notes)
  - [Debug Logging](#debug-logging)
- [Dependencies](#dependencies)
- [Contributing](#contributing)
- [License](#license)

## Features

- **Email Management**: Show the sign-in email's verification status, send verification emails, and change the sign-in email, with an "email sent" screen that points users to their Spam folder.
- **Account Link Section**: Easily integrate account linking for various providers, with customizable colors and accessibility support.
- **Credential Management**: Load and manage credentials for Apple, Google, and email/password logins.
- **Reauthentication Workflow**: Handle reauthentication for sensitive actions using custom alerts.
- **Social Sign-In Integration**: Seamlessly integrate [Apple Sign-In](https://developer.apple.com/documentation/authenticationservices) and [Google Sign-In](https://developers.google.com/identity/sign-in/ios) flows with reusable components.
- **Error Handling**: Robust error handling for common authentication issues.
- **Debug Logging**: Opt-in console logging for every authentication workflow via a `debugEnabled` flag.

## Installation

NnCredentialKit requires iOS 17 or later and Swift 6.0 or later.

### Xcode Projects

To integrate `NnCredentialKit` into your Xcode project using Swift Package Manager:

1. In Xcode, go to **File > Swift Packages > Add Package Dependency**.
2. Enter the following repository URL:

   ```
   https://github.com/nikolainobadi/NnCredentialKit
   ```

3. Choose the version `4.0.0`.
4. Select the target where you want to add the package.

### Swift Package

If you are using `NnCredentialKit` in another Swift package, add it to your `Package.swift` dependencies:

```swift
.package(url: "https://github.com/nikolainobadi/NnCredentialKit", from: "4.0.0")
```

Then, in the target you want to use `NnCredentialKit`, add it to the list of dependencies:

```swift
.target(
    name: "YourTargetName",
    dependencies: [
        .product(name: "NnCredentialKit", package: "NnCredentialKit"),
        .product(name: "NnCredentialKitAccessibility", package: "NnCredentialKit") // optional for access to accessibility identifiers
    ]
)
```

## Usage

> Import `NnCredentialKit` in your Swift file and implement the required delegates to start managing authentication flows.

### Social Sign-In

`GoogleSignInService` and `AppleSignInService` help manage Google and Apple sign-ins.

```swift
let appleCredentialInfo = try await AppleSignInService().createAppleTokenInfo()
let googleCredentialInfo = try await GoogleSignInService(viewController: viewController).signIn()
```

Alternatively, you can use `SocialCredentialManager` to handle both operations:

```swift
let socialManager = SocialCredentialManager(appleSignInScopes: [.email])
let appleCredentialInfo = try await socialManager.loadAppleCredential()
let googleCredentialInfo = try await socialManager.loadGoogleCredential()
```

The top-most `UIViewController` will be used automatically during **Google Sign-In**. The method to retrieve it is below:

```swift
extension UIApplication {
    func getTopViewController() -> UIViewController? {
        var topController = connectedScenes
            .filter { $0.activationState == .foregroundActive }
            .map { $0 as? UIWindowScene }
            .compactMap { $0 }
            .first?
            .windows
            .filter { $0.isKeyWindow }
            .first?
            .rootViewController
        
        // ensures any presented views will be treated as 'top-most' viewController
        while let presentedViewController = topController?.presentedViewController {
            topController = presentedViewController
        }
        
        return topController
    }
}
```

### Account Linking

The `AccountLinkSection` view provides a way to display and manage linked accounts within your app. It supports Apple, Google, and email/password providers. It requires an `AccountLinkSectionColorsConfig` for customizing text colors and an `AccountLinkDelegate` to perform the credential linking.

```swift
import NnCredentialKit

struct ContentView: View {
    var body: some View {
        AccountLinkSection(
            config: .init(providerNameColor: .primary, emailColor: .secondary),
            delegate: YourAccountLinkDelegate(),
            appleSignInScopes: [.email, .fullName],
            preventUnlinkingLastProvider: true
        ) { delegate in
            Button(delegate.buttonText) {
                Task {
                    try? await delegate.linkAction()
                }
            }
        }
    }
}
```

If your SwiftUI view owns an `AccountLinkViewModel`, store it with `@State`. The model uses `@Observable`. Pass it to child views as a plain property, or use `@Bindable` when you need bindings.

#### Preventing Unlinking of Last Provider

By default, `preventUnlinkingLastProvider` is set to `true`, which prevents users from unlinking their only authentication method. This ensures users always have at least one way to sign in. When enabled, the link/unlink button is automatically hidden when a provider is the only one linked to the account.

Set `preventUnlinkingLastProvider: false` to allow users to unlink their last provider (not recommended for most use cases).

#### Email Typo Suggestions

Pass `emailSuggestion:` to `AccountLinkSection` (or `AccountLinkViewModel`) to catch typos in the email a user enters when linking email/password. Return a corrected address for a likely typo or `nil` to keep the original input. When the proposed address differs beyond letter case, a "Did you mean …?" alert offers the user a choice. The password carries through either way. This example uses `NnEmailTypoChecker` from NnLoginUI.

```swift
AccountLinkSection(
    config: .init(),
    delegate: accountLinkDelegate,
    appleSignInScopes: [.email],
    emailSuggestion: { NnEmailTypoChecker().suggestion(for: $0) }
) { delegate in
    Button(delegate.buttonText) {
        Task {
            try? await delegate.linkAction()
        }
    }
}
```

### Email Management

`EmailStatusSection` shows the sign-in email, its verification status, and a Change Email button. Verify Email appears for unverified addresses. The section hides itself if the delegate returns `nil` for an account without an email/password provider. While the status is visible, the section refreshes it when the app becomes active.

Change Email opens `ChangeEmailView`, which asks for the new email and the current password. The kit reauthenticates with that password through your delegate's `reauthenticate(with:)`, then calls `changeEmail(to:)` to send a link that confirms the new address before the change takes effect. After either send, `EmailSentView` shows where the link went, suggests checking Spam, and offers Open Mail and Resend. Pass `sampleInfo:` to show a sample of your email. Use `EmailManagementConfig` to customize the colors and background, hide Open Mail with `showsOpenMailButton: false`, or disable automatic focus with `focusesNewEmailOnAppear: false`.

```swift
import SwiftUI
import NnCredentialKit

struct SettingsView: View {
    let emailAccountDelegate: any EmailAccountDelegate

    var body: some View {
        List {
            EmailStatusSection(
                delegate: emailAccountDelegate,
                sampleInfo: .init(
                    senderName: "MyApp",
                    senderAddress: "noreply@myapp.firebaseapp.com",
                    verification: .init(subject: "Verify your email for MyApp", previewText: "Follow this link to verify your email address.", buttonText: "Verify email"),
                    emailChange: .init(subject: "Verify your new email for MyApp", previewText: "Follow this link to verify your new email address.", buttonText: "Verify new email")
                )
            )
        }
    }
}
```

`EmailAccountDelegate` extends `ReauthenticationDelegate`. Supply `loadLinkedProviders()` and handle `.emailPassword(email:password:)` in `reauthenticate(with:)` so the change form can confirm the current password. If you use Firebase Authentication, the following methods go in your delegate implementation and use the `handleAuthOperation` helper below. Import `FirebaseAuth` in that file.

```swift
func loadEmailAccountStatus() async throws -> EmailAccountStatus? {
    guard let user = Auth.auth().currentUser else {
        return nil
    }

    try await user.reload() // picks up verification done in Mail
    guard let email = user.email,
          user.providerData.contains(where: { $0.providerID == EmailAuthProviderID }) else {
        return nil
    }

    return .init(email: email, isVerified: user.isEmailVerified)
}

func sendEmailVerification() async -> AccountCredentialResult {
    guard let user = Auth.auth().currentUser else {
        return .failure(EmailChangeError.noEmailAccount)
    }
    return await handleAuthOperation { try await user.sendEmailVerification() }
}

func changeEmail(to newEmail: String) async -> AccountCredentialResult {
    guard let user = Auth.auth().currentUser else {
        return .failure(EmailChangeError.noEmailAccount)
    }
    return await handleAuthOperation { try await user.sendEmailVerification(beforeUpdatingEmail: newEmail) }
}
```

After successfully sending a change link, the kit saves the requested address. If your app detects a revoked session after the user confirms the change, call `PendingEmailChangeStore().consume()` to retrieve that address for your sign-in message. The default store returns addresses saved within 72 hours and clears the entry when consumed. If you pass a custom `pendingStore:`, use the same store when consuming it.

To offer typo corrections ("Did you mean gmail.com?"), pass `emailSuggestion:`, for example NnLoginUI's `NnEmailTypoChecker().suggestion(for:)`.

### Firebase Integration Notes

When using **Firebase Authentication**, it's common for operations like updating sensitive user information (email, password, or account linking) to fail if the user’s sign-in session is considered too old. Firebase throws an error with the `.requiresRecentLogin` code in these cases.

**NnCredentialKit** is designed to handle this automatically by providing a **secure reauthentication flow** whenever a `.reauthRequired` result occurs. After reauthentication is successfully completed, the originally intended operation is automatically retried without any extra logic needed in your code.

This ensures smooth Firebase integration, especially for:

- Linking additional sign-in providers
- Deleting user accounts
- Sending email verification and changing the sign-in email
- Updating sensitive credentials

For email verification and email changes, the kit retries once after successful reauthentication.

#### Detecting `.requiresRecentLogin` Errors

When performing Firebase auth operations, you can detect if reauthentication is needed using the following helper:

```swift
func handleAuthOperation(_ operation: @escaping () async throws -> Void) async -> AccountCredentialResult {
    do {
        try await operation()
        return .success
    } catch let nsError as NSError {
        if let authError = AuthErrorCode(rawValue: nsError.code), authError == .requiresRecentLogin {
            return .reauthRequired
        }
        return .failure(nsError)
    }
}
```

#### Example: Wrapping Firebase Auth Operations

You can integrate `handleAuthOperation` inside your `AccountLinkDelegate` implementation like this:

```swift
func linkProvider(with type: CredentialType) async -> AccountCredentialResult {
    return await handleAuthOperation {
        try await delegate.link(to: type)
    }
}

func unlinkProvider(_ type: AuthProviderType) async -> AccountCredentialResult {
    return await handleAuthOperation {
        try await delegate.unlink(from: type)
    }
}
```

In these examples:
- `delegate.link(to:)` and `delegate.unlink(from:)` represent your Firebase linking/unlinking methods.
- `handleAuthOperation` ensures any `.requiresRecentLogin` Firebase error is automatically escalated to `.reauthRequired`, allowing NnCredentialKit to seamlessly handle reauthentication.

### Debug Logging

Every main entry point accepts a `debugEnabled` parameter (defaults to `false`). When enabled, NnCredentialKit prints workflow details to the console, prefixed with `[NnCredentialKit]`. The flag is automatically threaded through to all internal components.

```swift
// SwiftUI account linking
AccountLinkSection(
    config: .init(),
    delegate: YourAccountLinkDelegate(),
    appleSignInScopes: [.email],
    debugEnabled: true
) { delegate in
    // ...
}

// Account deletion
let deleter = AccountDeleter(delegate: yourDelegate, debugEnabled: true)

// Standalone services
let appleService = AppleSignInService(debugEnabled: true)
let googleService = GoogleSignInService(viewController: viewController, debugEnabled: true)
let socialManager = SocialCredentialManager(appleSignInScopes: [.email], debugEnabled: true)
```

Log messages cover workflow steps, cancellations, and failures. To log email management, pass `debugEnabled: true` to `EmailStatusSection` or to an `EmailAccountViewModel` you own. Email workflow failures include the error's localized description.

## Dependencies

`NnCredentialKit` depends on the following external libraries:

- [GoogleSignIn](https://developers.google.com/identity/sign-in/ios) (Google Sign-In)
- [AuthenticationServices](https://developer.apple.com/documentation/authenticationservices) (Apple Sign-In)

## Contributing

Any feedback or ideas to enhance NnCredentialKit would be greatly appreciated.  
Please feel free to [open an issue](https://github.com/nikolainobadi/NnCredentialKit/issues) or submit a pull request if you'd like to help improve this Swift package.

## License

`NnCredentialKit` is available under the MIT license. See the LICENSE file for more information.
