import SwiftUI

/// A password field with a show/hide toggle.
///
/// Intentionally duplicates the look of NnLoginUI's `NnLoginField` so the kit takes no UI dependency;
/// keep the two visually in sync.
struct SecurePasswordField: View {
    @Binding var text: String
    @State private var isShowingPassword = false

    let placeholder: String
    let tint: Color

    var body: some View {
        HStack {
            Group {
                if isShowingPassword {
                    TextField(placeholder, text: $text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } else {
                    SecureField(placeholder, text: $text)
                }
            }
            .textContentType(.password)
            .accessId(.currentPasswordField)

            Button {
                isShowingPassword.toggle()
            } label: {
                Image(systemName: isShowingPassword ? "eye.slash" : "eye")
                    .foregroundStyle(tint)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isShowingPassword ? "Hide password" : "Show password")
            .accessId(.togglePasswordVisibilityButton)
        }
    }
}
