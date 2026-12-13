import SwiftUI
import NnCredentialKitAccessibility

extension View {
    func accessId(_ id: CredentialKitAccessibilityId) -> some View {
        accessibilityIdentifier(id.rawValue)
    }
}
