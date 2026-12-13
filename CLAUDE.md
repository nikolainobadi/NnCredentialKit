# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

NnCredentialKit is a Swift Package providing authentication workflows for iOS apps (iOS 17+): email/password sign-up, Apple Sign-In, Google Sign-In, account linking, reauthentication, account deletion, email verification, and email changes with Firebase integration. For API details, consult the `nn-credential-kit` skill in `Skills/nn-credential-kit` (see **API documentation** below); for test conventions, the `swift-unit-tests` skill is the authority.

## Build & Test Policy

**IMPORTANT**: This is an iOS-only package. Build and test commands should only be run when specifically requested by the user. Do not automatically run builds or tests after making changes.

`swift build` and `swift test` fail on macOS due to iOS-only dependencies (UIKit, AuthenticationServices). Use the iOS Simulator:

```bash
# Run tests (only when explicitly requested)
xcodebuild test -scheme NnCredentialKit-Package -destination 'platform=iOS Simulator,name=iPhone 17'
```

## Firebase Integration

When implementing operations on `AccountLinkDelegate`, `DeleteAccountDelegate`, or `EmailAccountDelegate` that return `AccountCredentialResult`, map Firebase's `AuthErrorCode.requiresRecentLogin` to `.reauthRequired`. The package presents credential selection UI and retries the original operation after successful reauthentication. `ReauthenticationDelegate` supplies linked providers and performs the reauthentication.

## Account Linking and Email Management

`AccountLinkViewModel` and `EmailAccountViewModel` use Observation. `AccountLinkSection` and `EmailStatusSection` store their view models in `@State`. Keep the view model and manager initializers free of side effects because SwiftUI can evaluate the initial value again when the parent recreates the view. Load providers in `AccountLinkSection` on appearance and refresh email status through `EmailStatusSection`.

`EmailStatusSection` uses `EmailAccountDelegate` to load the sign-in email and verification status. Return `nil` for accounts without an email/password provider. Reload the Firebase user before returning status so verification completed in Mail appears when the app becomes active.

For an initial email change, the view model reauthenticates with the current email and password before calling `changeEmail(to:)` to send a verify-before-update link. Verification and change-link requests that return `.reauthRequired` get one retry after reauthentication. Resending a change link does not reuse the current password. After a successful send, the kit saves the pending address. When the app detects session revocation, `PendingEmailChangeStore.consume()` retrieves and clears the pending address, which is valid for 72 hours by default.

The optional `emailSuggestion:` closure on `AccountLinkSection` and `EmailStatusSection` lets users choose a correction or keep the typed address. Both choices retain the password entered for the current submission.

## CI/CD

The `build` job in `.github/workflows/ci.yml` runs tests on the iPhone 17 simulator using the `xcode-27` runner. Note: the test suite uses backtick raw-identifier test names, which require Swift 6.2+ to compile.

## API documentation lives in this repo

The published `nn-credential-kit` skill — the API reference consumers install — is checked in at
`Skills/nn-credential-kit`. It is not a copy of something maintained elsewhere; this is the source.
It is served to Claude Code by the public `nn-swift-skills` marketplace as a `git-subdir` source
pinned to a release tag. The project enables it as `nn-credential-kit@nn-skills-marketplace` in
`.claude/settings.json`.

`Skills/nn-credential-kit/.claude-plugin/plugin.json` deliberately has **no `version` field**, and one
must not be reintroduced. Git-based plugin sources are cached by commit sha, so a hand-typed version
number is unverified by anything and goes stale silently — exactly the drift this arrangement exists
to end. The version that matters is the marketplace entry's `ref`.

## Releasing

The marketplace entry for this skill is pinned to a release tag, not to `main`. Two consequences:

- **Doc changes ship on release, not on merge.** Merging a correction to `Skills/` changes nothing
  for anyone reading the skill until the next tag is pushed. This is intentional — the docs a
  consumer reads always describe a version they can actually depend on — but it surprises people who
  just merged a fix and cannot see it.
- **The pin requires a manual cross-repo update.** Update the skill entry's `ref` in
  `nikolainobadi/nn-swift-skills` to the release tag. This repository has no tag-push workflow
  to bump it; an unbumped `ref` continues serving the previous release's docs.
