import SwiftUI

/// A section showing the sign-in email, its verification status, and Verify and Change buttons.
///
/// Shows nothing once loaded if the account has no email/password provider.
/// Loads the status when first shown and refreshes it whenever the app becomes active, to pick up verification done in Mail.
public struct EmailStatusSection: View {
    // `State(initialValue:)` builds a view model on every parent re-render and keeps only the first,
    // so `EmailAccountViewModel`, `CredentialManager`, and `ReauthenticationManager` initializers must stay side-effect free.
    @State private var viewModel: EmailAccountViewModel
    let config: EmailManagementConfig
    let sampleInfo: EmailSampleInfo?
    let presentsSentSheet: Bool
    let onEmailSent: ((EmailSentKind) -> Void)?

    /// Initializes the section with a view model you own, so you can call `refreshStatus()` yourself (for example after linking an email provider).
    /// - Parameters:
    ///   - viewModel: The view model driving the section.
    ///   - config: The colors for the section and the views it presents.
    ///   - sampleInfo: What the app's emails look like, shown on Email Sent.
    ///   - presentsSentSheet: When `false`, the kit's Email Sent screen is not shown; use `onEmailSent` to show your own, then call `finishEmailSent()`. Defaults to `true`.
    ///   - onEmailSent: Called after a verification email or change link is sent.
    public init(
        viewModel: EmailAccountViewModel,
        config: EmailManagementConfig = .init(),
        sampleInfo: EmailSampleInfo? = nil,
        presentsSentSheet: Bool = true,
        onEmailSent: ((EmailSentKind) -> Void)? = nil
    ) {
        self.config = config
        self.sampleInfo = sampleInfo
        self.onEmailSent = onEmailSent
        self.presentsSentSheet = presentsSentSheet
        self._viewModel = .init(initialValue: viewModel)
    }

    /// Initializes the section with a delegate; the section owns its view model.
    /// - Parameters:
    ///   - delegate: The delegate responsible for the email operations and reauthentication.
    ///   - config: The colors for the section and the views it presents.
    ///   - sampleInfo: What the app's emails look like, shown on Email Sent.
    ///   - pendingStore: Remembers the requested new email. Defaults to `PendingEmailChangeStore()`.
    ///   - emailSuggestion: Returns a corrected address for a likely typo, or `nil`. Defaults to no suggestions.
    ///   - presentsSentSheet: When `false`, the kit's Email Sent screen is not shown; use `onEmailSent` to show your own, then call `finishEmailSent()`. Defaults to `true`.
    ///   - onEmailSent: Called after a verification email or change link is sent.
    ///   - debugEnabled: When `true`, prints email workflow details to the console. Nothing is printed when `false` (default).
    public init(
        delegate: EmailAccountDelegate,
        config: EmailManagementConfig = .init(),
        sampleInfo: EmailSampleInfo? = nil,
        pendingStore: PendingEmailChangeStore = .init(),
        emailSuggestion: (@Sendable (String) -> String?)? = nil,
        presentsSentSheet: Bool = true,
        onEmailSent: ((EmailSentKind) -> Void)? = nil,
        debugEnabled: Bool = false
    ) {
        self.init(
            viewModel: .init(delegate: delegate, pendingStore: pendingStore, emailSuggestion: emailSuggestion, debugEnabled: debugEnabled),
            config: config,
            sampleInfo: sampleInfo,
            presentsSentSheet: presentsSentSheet,
            onEmailSent: onEmailSent
        )
    }

    public var body: some View {
        Section {
            if let status = viewModel.status {
                // Presentation modifiers live on one row: modifiers on a `Section` in a `List` apply to every row.
                statusRow(status)
                    .modifier(presentations)

                if !status.isVerified {
                    Button("Verify Email") {
                        Task {
                            await viewModel.sendVerification()
                        }
                    }
                    .disabled(viewModel.isSubmitting)
                    .accessId(.verifyEmailButton)
                }

                Button("Change Email") {
                    viewModel.startChangingEmail()
                }
                .accessId(.changeEmailButton)
            } else if !viewModel.hasLoadedStatus {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .task {
                        await viewModel.refreshStatus()
                    }
            }
        } header: {
            if viewModel.status != nil {
                Text("Email")
            }
        }
        .tint(config.tintColor)
    }

    private var presentations: Presentations {
        Presentations(viewModel: viewModel, config: config, sampleInfo: sampleInfo, presentsSentSheet: presentsSentSheet, onEmailSent: onEmailSent)
    }
}

// MARK: - Subviews
private extension EmailStatusSection {
    func statusRow(_ status: EmailAccountStatus) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(status.email)
                .foregroundStyle(config.emailColor)
                .accessId(.emailStatusLabel)

            Label(status.isVerified ? "Verified" : "Not verified", systemImage: status.isVerified ? "checkmark.seal.fill" : "exclamationmark.circle")
                .font(.caption)
                .foregroundStyle(status.isVerified ? config.verifiedColor : config.unverifiedColor)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Presentations
private extension EmailStatusSection {
    /// The scene refresh, sheets, and error alert, attached to a single row.
    struct Presentations: ViewModifier {
        @Bindable var viewModel: EmailAccountViewModel
        @Environment(\.scenePhase) private var scenePhase

        let config: EmailManagementConfig
        let sampleInfo: EmailSampleInfo?
        let presentsSentSheet: Bool
        let onEmailSent: ((EmailSentKind) -> Void)?

        func body(content: Content) -> some View {
            content
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        Task {
                            await viewModel.refreshStatus()
                        }
                    }
                }
                .onChange(of: viewModel.sentEmail) { _, sentEmail in
                    if let sentEmail, !sentEmail.isEmailChange {
                        onEmailSent?(sentEmail)
                    }
                }
                .sheet(isPresented: $viewModel.isShowingChangeEmail, onDismiss: finishEmailChangeIfNeeded) {
                    NavigationStack {
                        ChangeEmailView(viewModel: viewModel, config: config, sampleInfo: sampleInfo, presentsSentSheet: presentsSentSheet, onEmailSent: onEmailSent)
                            .navigationTitle("Change Email")
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) {
                                    Button("Cancel") {
                                        viewModel.isShowingChangeEmail = false
                                    }
                                }
                            }
                    }
                }
                .sheet(item: verificationSheetBinding) { kind in
                    NavigationStack {
                        EmailSentView(kind: kind, viewModel: viewModel, sampleInfo: sampleInfo, config: config)
                    }
                }
                .alert("Something Went Wrong", isPresented: errorBinding) {
                    Button("OK", role: .cancel) { }
                } message: {
                    Text(viewModel.errorMessage ?? "")
                }
        }

        /// Clears a sent email change left on Email Sent when the sheet is swiped down.
        private func finishEmailChangeIfNeeded() {
            if viewModel.sentEmail?.isEmailChange == true {
                viewModel.finishEmailSent()
            }
        }

        private var isVerificationSheetVisible: Bool {
            guard presentsSentSheet, let sentEmail = viewModel.sentEmail else {
                return false
            }

            return !sentEmail.isEmailChange
        }

        private var verificationSheetBinding: Binding<EmailSentKind?> {
            Binding(
                get: { isVerificationSheetVisible ? viewModel.sentEmail : nil },
                set: { if $0 == nil { viewModel.finishEmailSent() } }
            )
        }

        /// `ChangeEmailView` and Email Sent show their own errors while they are up.
        private var errorBinding: Binding<Bool> {
            Binding(
                get: { viewModel.error != nil && !viewModel.isShowingChangeEmail && !isVerificationSheetVisible },
                set: { if !$0 { viewModel.error = nil } }
            )
        }
    }
}

#if DEBUG
// MARK: - Preview
#Preview {
    List {
        EmailStatusSection(delegate: PreviewEmailAccountDelegate())
    }
}
#endif
