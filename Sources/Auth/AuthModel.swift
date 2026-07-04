import SwiftUI
import LocalAuthentication

/// Drives the sign-in experience, following the uploaded design steps:
/// Login → Verify phone → Send OTP → OTP code → app.
@MainActor
@Observable
final class AuthModel {
    enum Step {
        case login
        case verifyPhone
        case otp
        case forgotEmail
        case forgotOTP
        case resetPassword
        case resetSuccess
        case authenticated
    }

    // Navigation
    var step: Step = .login

    // Login fields
    var email = ""
    var password = ""
    var revealPassword = false
    var isSubmittingLogin = false
    var loginError: String?

    // OTP
    /// Masked destination shown on the verification screen.
    let maskedPhone = "+213 ··· ··· 93"
    var otp = ""
    var isVerifying = false
    var verifyError: String?
    var resendSeconds = 0
    private var resendTask: Task<Void, Never>?

    var canResend: Bool { resendSeconds == 0 }

    // MARK: Validation

    private var trimmedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canSubmitLogin: Bool {
        !trimmedEmail.isEmpty && !password.isEmpty && !isSubmittingLogin
    }

    // MARK: Login

    func submitLogin() async {
        loginError = nil

        // Demo auth: just require both fields to be filled so login always works.
        guard !trimmedEmail.isEmpty else {
            loginError = "Enter your email to continue."
            return
        }
        guard !password.isEmpty else {
            loginError = "Enter your password to continue."
            return
        }

        isSubmittingLogin = true
        try? await Task.sleep(for: .milliseconds(850))
        isSubmittingLogin = false

        // Credentials accepted → go to the phone-verification step.
        withAnimation(.smooth(duration: 0.4)) {
            step = .verifyPhone
        }
    }

    // MARK: Verify phone

    func sendOTP() {
        sendCode()
        withAnimation(.smooth(duration: 0.4)) {
            step = .otp
        }
    }

    // MARK: OTP

    /// "Sends" the verification code and (re)starts the resend countdown.
    func sendCode() {
        otp = ""
        verifyError = nil
        startResendCountdown()
    }

    func resend() {
        guard canResend else { return }
        sendCode()
    }

    func verifyOTP() async {
        guard otp.count == 6, !isVerifying else { return }

        isVerifying = true
        verifyError = nil
        try? await Task.sleep(for: .milliseconds(750))
        isVerifying = false

        // Demo rule: any 6-digit code works except all-zeros (shows the error path).
        if otp == "000000" {
            verifyError = "That code didn't match. Try again."
            otp = ""
            return
        }

        resendTask?.cancel()
        withAnimation(.smooth(duration: 0.45)) {
            step = .authenticated
        }
    }

    private func startResendCountdown() {
        resendSeconds = 55
        resendTask?.cancel()
        resendTask = Task { @MainActor [weak self] in
            while let self, self.resendSeconds > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                self.resendSeconds -= 1
            }
        }
    }

    func backToLogin() {
        resendTask?.cancel()
        verifyError = nil
        otp = ""
        withAnimation(.smooth(duration: 0.4)) {
            step = .login
        }
    }

    // MARK: Forgot password (front-end only)

    var resetEmail = ""
    var newPassword = ""
    var confirmPassword = ""
    var revealNewPassword = false
    var resetError: String?
    var isProcessingReset = false

    var canSendReset: Bool {
        !resetEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isProcessingReset
    }

    var canCompleteReset: Bool {
        newPassword.count >= 6 && newPassword == confirmPassword && !isProcessingReset
    }

    func openForgotPassword() {
        resetEmail = email
        resetError = nil
        otp = ""
        newPassword = ""
        confirmPassword = ""
        withAnimation(.smooth(duration: 0.4)) {
            step = .forgotEmail
        }
    }

    func sendResetCode() {
        guard canSendReset else { return }
        otp = ""
        resetError = nil
        startResendCountdown()
        withAnimation(.smooth(duration: 0.4)) {
            step = .forgotOTP
        }
    }

    func verifyResetCode() async {
        guard otp.count == 6, !isProcessingReset else { return }

        isProcessingReset = true
        resetError = nil
        try? await Task.sleep(for: .milliseconds(700))
        isProcessingReset = false

        // Demo rule: any 6-digit code works except all-zeros.
        if otp == "000000" {
            resetError = "That code didn't match. Try again."
            otp = ""
            return
        }

        resendTask?.cancel()
        withAnimation(.smooth(duration: 0.4)) {
            step = .resetPassword
        }
    }

    func completeReset() async {
        guard newPassword.count >= 6 else {
            resetError = "Password must be at least 6 characters."
            return
        }
        guard newPassword == confirmPassword else {
            resetError = "Passwords don't match."
            return
        }

        isProcessingReset = true
        resetError = nil
        try? await Task.sleep(for: .milliseconds(800))
        isProcessingReset = false

        password = ""
        withAnimation(.smooth(duration: 0.45)) {
            step = .resetSuccess
        }
    }

    func backToLoginFromReset() {
        resendTask?.cancel()
        resetError = nil
        otp = ""
        newPassword = ""
        confirmPassword = ""
        withAnimation(.smooth(duration: 0.4)) {
            step = .login
        }
    }

    // MARK: Face ID / Touch ID (one-tap sign-in)

    var biometryType: LABiometryType {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .none
        }
        return context.biometryType
    }

    var biometryLabel: String {
        switch biometryType {
        case .touchID: "Sign in with Touch ID"
        default:       "Sign in with Face ID"
        }
    }

    var biometryIcon: String {
        switch biometryType {
        case .touchID: "touchid"
        default:       "faceid"
        }
    }

    func authenticateWithBiometrics() async {
        let context = LAContext()
        var error: NSError?

        // If biometrics aren't enrolled (e.g. a fresh simulator), sign in directly
        // so the button still works for the demo.
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            signInDirectly()
            return
        }

        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Sign in to Fly+ Agent"
            )
            if success {
                signInDirectly()
            }
        } catch {
            // User cancelled or failed — stay on the login screen.
        }
    }

    private func signInDirectly() {
        resendTask?.cancel()
        withAnimation(.smooth(duration: 0.45)) {
            step = .authenticated
        }
    }
}
