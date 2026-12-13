---
name: nn-credential-kit
description: NnCredentialKit Swift API reference for iOS authentication workflows (sign-up, social login, account linking, reauthentication, account deletion, email verification and email change) with Firebase integration. USE WHEN implementing Firebase auth, Apple Sign-In, Google Sign-In, account linking UI, reauthentication flows, account deletion, email verification, change email, credential management, NnCredentialKit.
user-invocable: true
---

# NnCredentialKit

Comprehensive authentication workflows for iOS apps — email/password sign-up, Apple Sign-In, Google Sign-In, account linking, reauthentication, account deletion, and email verification/change with Firebase integration.

**Dependency:** `https://github.com/nikolainobadi/NnCredentialKit.git` (from: `4.0.0`)
**Platforms:** iOS 17+ | **Swift:** 6.0

## Context Files

| File | Purpose | Load When |
|------|---------|-----------|
| `CoreApi.md` | Domain models, delegate protocols, error types, accessibility IDs | Implementing delegate protocols, handling credential results, defining auth providers |
| `FeaturesApi.md` | Account linking UI, account deletion, social credential management | Building account linking views, deleting accounts, managing social credentials |
| `EmailManagementApi.md` | Email status, verification, and email change: delegate, view model, views, pending-change store | Building email verification or change-email UI, implementing `EmailAccountDelegate` |
| `ProvidersApi.md` | Apple Sign-In and Google Sign-In services and credential models | Integrating Apple or Google sign-in directly, handling provider-specific credentials |

## Quick Reference

- **Delegate protocols** — Implement `AccountLinkDelegate`, `DeleteAccountDelegate`, or `EmailAccountDelegate` for the workflow you need. All three share `ReauthenticationDelegate`.
- **Account linking UI** — Use `AccountLinkSection` (SwiftUI view) or `AccountLinkViewModel` for custom UI
- **Email management** — Use `EmailStatusSection` (or `EmailAccountViewModel` with `ChangeEmailView`/`EmailSentView`) with an `EmailAccountDelegate`
- **Account deletion** — Use `AccountDeleter(delegate:)` for deletion with automatic reauthentication
- **Social sign-in** — `AppleSignInService` and `GoogleSignInService` provide standalone sign-in flows
- **Reauthentication** — Workflows prompt for a linked credential on `.reauthRequired`. Email operations retry once, and an initial change-email submission first reauthenticates with the current password.
- **Debug logging** — Pass `debugEnabled: true` to a workflow initializer that accepts it to print `[NnCredentialKit]` details. Keep sensitive values out of delegate error descriptions because those descriptions can appear in the console.

## Examples

**Example 1: Implement account linking UI**
```
Context: Building a settings screen with sign-in method management
-> Load FeaturesApi.md
-> Use AccountLinkSection with an AccountLinkDelegate
-> Provide a custom LinkButton view via @ViewBuilder
```

**Example 2: Implement account deletion**
```
Context: Adding a delete account button that handles reauthentication
-> Load CoreApi.md + FeaturesApi.md
-> Conform to DeleteAccountDelegate
-> Use AccountDeleter(delegate:) to handle the flow
```

**Example 3: Use social sign-in directly**
```
Context: Need Apple or Google credentials for custom auth flow
-> Load ProvidersApi.md
-> Use AppleSignInService or GoogleSignInService directly
-> Receive AppleCredentialInfo or GoogleCredentialInfo
```

**Example 4: Add email verification and change email**
```
Context: Settings screen should show whether the email is verified and let users change it
-> Load EmailManagementApi.md
-> Conform to EmailAccountDelegate (reload() before reading isEmailVerified)
-> Add EmailStatusSection. To show a sample card, pass EmailSampleInfo matching the app's email templates.
-> Let the app handle session revocation after confirmation. Use PendingEmailChangeStore to retrieve the requested address if needed.
```
