enum CredentialKitLogger {
    static func log(_ message: String, isEnabled: Bool) {
        if isEnabled {
            print("[NnCredentialKit] \(message)")
        }
    }
}
