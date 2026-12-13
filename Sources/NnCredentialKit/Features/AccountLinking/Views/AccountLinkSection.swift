import SwiftUI
import AuthenticationServices
import NnCredentialKitAccessibility

/// A section listing providers with link/unlink buttons.
public struct AccountLinkSection<LinkButton: View>: View {
    // `State(initialValue:)` builds a view model on every parent re-render and keeps only the first,
    // so `AccountLinkViewModel`, `CredentialManager`, and `ReauthenticationManager` initializers must stay side-effect free.
    @State private var viewModel: AccountLinkViewModel

    let config: AccountLinkSectionColorsConfig

    /// Builds each provider's button; the delegate runs the async link/unlink action.
    let linkButton: (AccountLinkButtonDelegate) -> LinkButton

    /// Initializes the section with the specified configuration, delegate, and Apple sign-in scopes.
    /// - Parameters:
    ///   - config: The color configuration for the section.
    ///   - delegate: The delegate responsible for handling account link actions.
    ///   - appleSignInScopes: The scopes to request during Apple Sign-In.
    ///   - preventUnlinkingLastProvider: When true, hides the link button if the provider is the only one linked. Defaults to true.
    ///   - emailSuggestion: Returns a corrected address for a likely typo in the email entered when linking email/password, or `nil` to accept it as typed. Defaults to `nil` (no check).
    ///   - debugEnabled: When `true`, prints account link details to the console. Nothing is printed when `false` (default).
    public init(
        config: AccountLinkSectionColorsConfig,
        delegate: AccountLinkDelegate,
        appleSignInScopes: [ASAuthorization.Scope],
        preventUnlinkingLastProvider: Bool = true,
        emailSuggestion: (@Sendable (String) -> String?)? = nil,
        debugEnabled: Bool = false,
        @ViewBuilder linkButton: @escaping (AccountLinkButtonDelegate) -> LinkButton
    ) {
        self.config = config
        self.linkButton = linkButton
        self._viewModel = .init(
            initialValue: AccountLinkViewModel(delegate: delegate, appleSignInScopes: appleSignInScopes, preventUnlinkingLastProvider: preventUnlinkingLastProvider, emailSuggestion: emailSuggestion, debugEnabled: debugEnabled)
        )
    }
    
    public var body: some View {
        Section("Sign-in Methods") {
            ForEach(viewModel.providers, id: \.name) { provider in
                HStack {
                    VStack(alignment: .leading) {
                        Text(provider.name)
                            .font(.title3)
                            .foregroundStyle(config.providerNameColor)

                        if !provider.linkedEmail.isEmpty {
                            Text(provider.linkedEmail)
                                .foregroundStyle(config.emailColor)
                        }
                    }

                    Spacer()

                    if viewModel.shouldShowButton(for: provider) {
                        linkButton(.init(provider: provider, onLinkAction: viewModel.linkAction(_:)))
                            .accessibilityIdentifier(CredentialKitAccessibilityId.accountLinkButton.rawValue)
                    }
                }
            }
        }
        .onAppear {
            viewModel.loadProviders()
        }
    }
}

#if DEBUG
// MARK: - Preview
#Preview {
    final class PreviewDelegate: AccountLinkDelegate, @unchecked Sendable {
        func loadLinkedProviders() -> [AuthProvider] { [] }
        func loadSupportedProviders() -> [AuthProvider] { [] }
        func reauthenticate(with credientialType: CredentialType) async throws { }
        func linkProvider(with: CredentialType) async -> AccountCredentialResult { .success }
        func unlinkProvider(_ type: AuthProviderType) async -> AccountCredentialResult { .success }
    }
    
    return AccountLinkSection(config: .init(), delegate: PreviewDelegate(), appleSignInScopes: []) { delegate in
        Button(delegate.buttonText) {
            Task {
                let result = try? await delegate.linkAction()
                print("Link action result: \(result == .success ? "success" : "canceled")")
            }
        }
    }
}
#endif
