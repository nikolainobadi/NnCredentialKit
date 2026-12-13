import SwiftUI

/// Confirms an email was sent: where it went, a spam tip, a sample of the email, Open Mail (unless `config` hides it), and Resend.
///
/// Place it inside a `NavigationStack`; Done calls `finishEmailSent()`. The back button is hidden because the email is already sent.
public struct EmailSentView: View {
    @Bindable var viewModel: EmailAccountViewModel
    @Environment(\.openURL) private var openURL

    let kind: EmailSentKind
    let sampleInfo: EmailSampleInfo?
    let config: EmailManagementConfig

    /// Initializes the view.
    /// - Parameters:
    ///   - kind: Which email was sent.
    ///   - viewModel: Handles Resend and Done.
    ///   - sampleInfo: What the app's emails look like. The sample card is hidden when `nil`.
    ///   - config: The colors for the view, and whether it shows Open Mail.
    public init(kind: EmailSentKind, viewModel: EmailAccountViewModel, sampleInfo: EmailSampleInfo? = nil, config: EmailManagementConfig = .init()) {
        self.kind = kind
        self.config = config
        self.viewModel = viewModel
        self.sampleInfo = sampleInfo
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                spamTip

                if let sampleInfo {
                    sampleCard(sampleInfo)
                }

                actions
            }
            .padding()
        }
        .emailManagementBackground(config.background)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    viewModel.finishEmailSent()
                }
                .accessId(.emailSentDoneButton)
            }
        }
        .tint(config.tintColor)
        .sensoryFeedback(.success, trigger: viewModel.resendAvailableAt)
        .alert("Something Went Wrong", isPresented: errorBinding) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
}

// MARK: - Subviews
private extension EmailSentView {
    var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "envelope.badge")
                .font(.system(size: 44))
                .foregroundStyle(config.tintColor)
                .accessibilityHidden(true)

            Text("Check Your Inbox")
                .font(.title2.bold())

            message

            if kind.isEmailChange {
                Text("Your sign-in email changes only after you tap the link. You'll then be signed out and need to sign in again with the new address.")
                    .font(.callout)
                    .foregroundStyle(config.secondaryTextColor)
            }
        }
    }

    var message: Text {
        let email = Text(kind.email).bold()

        switch kind {
        case .verification:
            return Text("We sent a verification link to \(email). Tap it, then come back to the app.")
        case .emailChange:
            return Text("We sent a confirmation link to \(email).")
        }
    }

    var spamTip: some View {
        Label {
            Text("Don't see it? Check your Spam or Junk folder, and mark the message as Not Spam so future emails reach your inbox.")
                .font(.callout)
                .foregroundStyle(config.secondaryTextColor)
        } icon: {
            Image(systemName: "exclamationmark.bubble")
                .foregroundStyle(config.tintColor)
        }
    }

    func sampleCard(_ info: EmailSampleInfo) -> some View {
        let template = info.template(for: kind)

        return VStack(alignment: .leading, spacing: 8) {
            Text("Look for an email like this")
                .font(.caption.weight(.semibold))
                .foregroundStyle(config.secondaryTextColor)
                .textCase(.uppercase)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(info.senderName)
                        .font(.headline)

                    Spacer()

                    Text("now")
                        .font(.caption)
                        .foregroundStyle(config.secondaryTextColor)
                }

                Text(info.senderAddress)
                    .font(.caption)
                    .foregroundStyle(config.secondaryTextColor)

                Text(template.subject)
                    .font(.subheadline.weight(.semibold))

                Text(template.previewText)
                    .font(.subheadline)
                    .foregroundStyle(config.secondaryTextColor)
                    .lineLimit(2)

                Text(template.buttonText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(config.tintColor)
                    .padding(.top, 4)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.secondary, in: .rect(cornerRadius: 12))
        }
        .accessibilityElement(children: .combine)
    }

    var actions: some View {
        VStack(spacing: 12) {
            if config.showsOpenMailButton {
                Button {
                    if let url = URL(string: "message://") {
                        openURL(url)
                    }
                } label: {
                    Text("Open Mail")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .accessId(.emailSentOpenMailButton)
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let secondsLeft = viewModel.secondsUntilResend(at: context.date)

                Button {
                    Task {
                        await viewModel.resend()
                    }
                } label: {
                    Text(secondsLeft > 0 ? "Resend in \(secondsLeft)s" : "Resend Email")
                        .monospacedDigit()
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(secondsLeft > 0 || viewModel.isSubmitting)
                .accessId(.emailSentResendButton)
            }
        }
    }

    var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.error != nil },
            set: { if !$0 { viewModel.error = nil } }
        )
    }
}

#if DEBUG
// MARK: - Preview
#Preview {
    NavigationStack {
        EmailSentView(
            kind: .emailChange(newEmail: "new@example.com"),
            viewModel: .init(delegate: PreviewEmailAccountDelegate()),
            sampleInfo: .init(
                senderName: "MyApp",
                senderAddress: "noreply@myapp.firebaseapp.com",
                verification: .init(subject: "Verify your email for MyApp", previewText: "Follow this link to verify your email address.", buttonText: "Verify email"),
                emailChange: .init(subject: "Verify your new email for MyApp", previewText: "Follow this link to verify your new email address.", buttonText: "Verify new email")
            )
        )
    }
}

final class PreviewEmailAccountDelegate: EmailAccountDelegate, @unchecked Sendable {
    func loadLinkedProviders() -> [AuthProvider] { [] }
    func reauthenticate(with credientialType: CredentialType) async throws { }
    func loadEmailAccountStatus() async throws -> EmailAccountStatus? { .init(email: "tester@example.com", isVerified: false) }
    func sendEmailVerification() async -> AccountCredentialResult { .success }
    func changeEmail(to newEmail: String) async -> AccountCredentialResult { .success }
}
#endif
