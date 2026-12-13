struct EmailSignUpInfo {
    let email: String
    
    let password: String
    
    let confirm: String
    
    var passwordsMatch: Bool {
        return password == confirm
    }
}
