import SwiftUI

/// Colors for `AccountLinkSection`.
public struct AccountLinkSectionColorsConfig {
    public let providerNameColor: Color
    
    public let emailColor: Color
    
    /// Initializes the configuration with optional custom colors.
    /// - Parameters:
    ///   - providerNameColor: The color for the provider name. Default is `.primary`.
    ///   - emailColor: The color for the email text. Default is `.secondary`.
    public init(providerNameColor: Color = .primary, emailColor: Color = .secondary) {
        self.providerNameColor = providerNameColor
        self.emailColor = emailColor
    }
}
