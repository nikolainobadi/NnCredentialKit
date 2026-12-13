import SwiftUI

/// Colors for the email management views. Styling only; behavior is set through each view's initializer.
public struct EmailManagementConfig {
    public let tintColor: Color
    public let emailColor: Color
    public let secondaryTextColor: Color
    public let verifiedColor: Color
    public let unverifiedColor: Color

    /// Initializes the configuration with optional custom colors.
    /// - Parameters:
    ///   - tintColor: Buttons, text cursors, and the password visibility toggle. Default is `.accentColor`.
    ///   - emailColor: The current email address. Default is `.primary`.
    ///   - secondaryTextColor: Footers, tips, and the sample email preview. Default is `.secondary`.
    ///   - verifiedColor: The "Verified" badge. Default is `.green`.
    ///   - unverifiedColor: The "Not verified" badge. Default is `.orange`.
    public init(
        tintColor: Color = .accentColor,
        emailColor: Color = .primary,
        secondaryTextColor: Color = .secondary,
        verifiedColor: Color = .green,
        unverifiedColor: Color = .orange
    ) {
        self.tintColor = tintColor
        self.emailColor = emailColor
        self.secondaryTextColor = secondaryTextColor
        self.verifiedColor = verifiedColor
        self.unverifiedColor = unverifiedColor
    }
}
