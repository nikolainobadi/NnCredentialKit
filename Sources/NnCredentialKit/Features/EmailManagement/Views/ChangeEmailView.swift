import SwiftUI

/// A form for changing the sign-in email: current email, new email, current password, and Send Link.
///
/// Return on the new email field moves to the password field; return on the password field sends the link.
/// Sending dismisses the keyboard. Offers a typo suggestion when the view model has one, and pushes `EmailSentView` after the link is sent
/// unless `presentsSentSheet` is `false`, so place it inside a `NavigationStack`. When used outside `EmailStatusSection`,
/// watch `isShowingChangeEmail` (cleared when Email Sent is finished) to dismiss it.
public struct ChangeEmailView: View {
    @Bindable var viewModel: EmailAccountViewModel
    @FocusState private var focusedField: Field?
    @State private var didAutoFocus = false

    let config: EmailManagementConfig
    let sampleInfo: EmailSampleInfo?
    let presentsSentSheet: Bool
    let onEmailSent: ((EmailSentKind) -> Void)?

    /// Initializes the view.
    /// - Parameters:
    ///   - viewModel: The view model driving the form.
    ///   - config: The colors for the view, and whether the new email field is focused when it first appears.
    ///   - sampleInfo: What the app's emails look like, shown on Email Sent.
    ///   - presentsSentSheet: When `false`, the kit's Email Sent screen is not pushed; use `onEmailSent` to show your own, then call `finishEmailSent()`. Defaults to `true`.
    ///   - onEmailSent: Called after the change link is sent.
    public init(
        viewModel: EmailAccountViewModel,
        config: EmailManagementConfig = .init(),
        sampleInfo: EmailSampleInfo? = nil,
        presentsSentSheet: Bool = true,
        onEmailSent: ((EmailSentKind) -> Void)? = nil
    ) {
        self.config = config
        self.viewModel = viewModel
        self.sampleInfo = sampleInfo
        self.onEmailSent = onEmailSent
        self.presentsSentSheet = presentsSentSheet
    }

    public var body: some View {
        Form {
            Section("Current Email") {
                Text(viewModel.status?.email ?? "")
                    .foregroundStyle(config.emailColor)
            }

            Section {
                TextField("New email", text: $viewModel.newEmail)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .newEmail)
                    .submitLabel(.next)
                    .onSubmit {
                        focusedField = .password
                    }
                    .accessId(.newEmailField)

                SecurePasswordField(
                    text: $viewModel.currentPassword,
                    placeholder: "Current password",
                    tint: config.tintColor,
                    focus: $focusedField,
                    field: .password
                )
                .submitLabel(.send)
                .onSubmit(sendLink)
            } header: {
                Text("New Email")
            } footer: {
                Text("We'll send a link to your new email. Your sign-in email changes only after you tap it.")
                    .foregroundStyle(config.secondaryTextColor)
            }

            Section {
                Button(action: sendLink) {
                    if viewModel.isSubmitting {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("Send Link")
                            .frame(maxWidth: .infinity)
                    }
                }
                .disabled(viewModel.isSubmitting)
                .accessId(.submitEmailChangeButton)
            }
        }
        .emailManagementBackground(config.background)
        .tint(config.tintColor)
        .onAppear {
            guard !didAutoFocus else { return }

            didAutoFocus = true

            if config.focusesNewEmailOnAppear {
                focusedField = .newEmail
            }
        }
        .alert("Check Your Email", isPresented: suggestionBinding, presenting: viewModel.emailSuggestion) { suggestion in
            Button("Use Suggestion") {
                Task {
                    await viewModel.acceptSuggestion(suggestion)
                }
            }
            .accessId(.emailSuggestionAcceptButton)

            Button("Keep as Typed", role: .cancel) {
                Task {
                    await viewModel.keepTypedEmail()
                }
            }
            .accessId(.emailSuggestionKeepButton)
        } message: { suggestion in
            Text("Did you mean \(suggestion)?")
        }
        .alert("Something Went Wrong", isPresented: errorBinding) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .navigationDestination(item: sentScreenBinding) { kind in
            EmailSentView(kind: kind, viewModel: viewModel, sampleInfo: sampleInfo, config: config)
        }
        .onChange(of: viewModel.sentEmail) { _, sentEmail in
            if let sentEmail, sentEmail.isEmailChange {
                onEmailSent?(sentEmail)
            }
        }
    }
}

// MARK: - Focus
private extension ChangeEmailView {
    enum Field: Hashable {
        case newEmail, password
    }

    func sendLink() {
        guard !viewModel.isSubmitting else { return }

        focusedField = nil

        Task {
            await viewModel.submitEmailChange()
        }
    }
}

// MARK: - Bindings
private extension ChangeEmailView {
    var isSentScreenVisible: Bool {
        return presentsSentSheet && viewModel.sentEmail?.isEmailChange == true
    }

    var sentScreenBinding: Binding<EmailSentKind?> {
        Binding(
            get: { isSentScreenVisible ? viewModel.sentEmail : nil },
            set: { if $0 == nil { viewModel.finishEmailSent() } }
        )
    }

    var suggestionBinding: Binding<Bool> {
        Binding(
            get: { viewModel.emailSuggestion != nil },
            set: { if !$0 { viewModel.emailSuggestion = nil } }
        )
    }

    /// Email Sent shows its own errors while it is up.
    var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.error != nil && !isSentScreenVisible },
            set: { if !$0 { viewModel.error = nil } }
        )
    }
}

#if DEBUG
// MARK: - Preview
#Preview {
    NavigationStack {
        ChangeEmailView(viewModel: .init(delegate: PreviewEmailAccountDelegate()))
            .navigationTitle("Change Email")
    }
}
#endif
