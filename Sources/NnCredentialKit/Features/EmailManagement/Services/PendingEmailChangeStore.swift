import Foundation

/// Remembers a requested email change so the app can explain the forced sign-out after the user taps the link.
///
/// Save after the change link is sent; `consume()` after the app detects the revoked session.
// `@unchecked`: `UserDefaults` is documented as thread-safe but is not annotated `Sendable` in the SDK.
public struct PendingEmailChangeStore: @unchecked Sendable {
    private let maxAge: TimeInterval
    private let emailKey: String
    private let dateKey: String
    private let defaults: UserDefaults

    /// Initializes the store.
    /// - Parameters:
    ///   - defaults: The defaults to store the pending change in. Defaults to `.standard`.
    ///   - maxAge: How long a pending change stays valid. Defaults to 72 hours.
    ///   - keyPrefix: Prefix for the storage keys, to avoid clashing with app keys. Defaults to `"NnCredentialKit"`.
    public init(defaults: UserDefaults = .standard, maxAge: TimeInterval = 60 * 60 * 72, keyPrefix: String = "NnCredentialKit") {
        self.maxAge = maxAge
        self.defaults = defaults
        self.emailKey = "\(keyPrefix).pendingEmailChange"
        self.dateKey = "\(keyPrefix).pendingEmailChangeDate"
    }
}


// MARK: - Actions
public extension PendingEmailChangeStore {
    /// Stores `email` as the pending new address, replacing any earlier one.
    func save(_ email: String, date: Date = .now) {
        defaults.set(email, forKey: emailKey)
        defaults.set(date, forKey: dateKey)
    }

    /// Returns the pending email if it was saved within `maxAge`, otherwise `nil`. Always clears the stored values.
    func consume(now: Date = .now) -> String? {
        defer {
            defaults.removeObject(forKey: emailKey)
            defaults.removeObject(forKey: dateKey)
        }

        guard
            let email = defaults.string(forKey: emailKey),
            let date = defaults.object(forKey: dateKey) as? Date,
            now.timeIntervalSince(date) <= maxAge
        else {
            return nil
        }

        return email
    }
}
