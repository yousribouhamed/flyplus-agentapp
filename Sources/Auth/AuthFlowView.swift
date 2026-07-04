import SwiftUI

/// Top-level gate: shows the sign-in experience until authenticated, then the app.
struct AuthGateView: View {
    @State private var model = AuthModel()

    var body: some View {
        ZStack {
            if model.step == .authenticated {
                RootView()
                    .transition(.opacity)
            } else {
                AuthFlowView(model: model)
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.4), value: model.step)
    }
}

/// Switches between the login and OTP steps with a horizontal slide.
private struct AuthFlowView: View {
    @Bindable var model: AuthModel

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()

            switch model.step {
            case .login:
                LoginView(model: model)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            case .verifyPhone:
                VerifyPhoneView(model: model)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .otp:
                OTPView(model: model)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .forgotEmail:
                ForgotPasswordEmailView(model: model)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .forgotOTP:
                ForgotPasswordOTPView(model: model)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .resetPassword:
                ResetPasswordView(model: model)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .resetSuccess:
                ResetPasswordSuccessView(model: model)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            case .authenticated:
                EmptyView()
            }
        }
        .animation(.smooth(duration: 0.4), value: model.step)
    }
}

// MARK: - Login

private struct LoginView: View {
    @Bindable var model: AuthModel

    @FocusState private var focus: Field?

    private enum Field {
        case email, password
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer(minLength: 36)

                FlyPlusLogo(size: 60)
                    .padding(.bottom, 44)

                Text("Login to your Account")
                    .font(Theme.font(.title2, weight: .black))
                    .foregroundStyle(.primary)
                    .padding(.bottom, 28)

                VStack(spacing: 14) {
                    AuthField(
                        label: "Email",
                        text: $model.email,
                        icon: "envelope.fill"
                    ) {
                        TextField("", text: $model.email, prompt: Text("you@company.com").foregroundColor(Theme.muted))
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.next)
                            .focused($focus, equals: .email)
                            .onSubmit { focus = .password }
                    }

                    AuthField(
                        label: "Password",
                        text: $model.password,
                        icon: "lock.fill",
                        trailing: {
                            Button {
                                model.revealPassword.toggle()
                            } label: {
                                Image(systemName: model.revealPassword ? "eye.fill" : "eye.slash.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Theme.muted)
                            }
                            .buttonStyle(.plain)
                        }
                    ) {
                        Group {
                            if model.revealPassword {
                                TextField("", text: $model.password, prompt: Text("Your password").foregroundColor(Theme.muted))
                            } else {
                                SecureField("", text: $model.password, prompt: Text("Your password").foregroundColor(Theme.muted))
                            }
                        }
                        .textContentType(.password)
                        .submitLabel(.go)
                        .focused($focus, equals: .password)
                        .onSubmit { submit() }
                    }
                }

                HStack {
                    Spacer()
                    Button("Forgot password?") { model.openForgotPassword() }
                        .font(Theme.font(.subheadline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .buttonStyle(.plain)
                }
                .padding(.top, 10)

                if let error = model.loginError {
                    AuthErrorLabel(message: error)
                        .padding(.top, 14)
                }

                AuthPrimaryButton(
                    title: "Log In",
                    isLoading: model.isSubmittingLogin,
                    isEnabled: true,
                    action: submit
                )
                .padding(.top, 24)

                orDivider
                    .padding(.top, 18)

                biometricButton
                    .padding(.top, 16)

                HStack(spacing: 6) {
                    Text("Don't have an account?")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.primary)
                    Button("Sign up") {}
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(Theme.brand)
                        .buttonStyle(.plain)
                }
                .padding(.top, 22)

                Spacer(minLength: 24)

                PoweredBySGS()
                    .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.height - 80)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
    }

    private var orDivider: some View {
        HStack(spacing: 12) {
            Rectangle().fill(Theme.muted.opacity(0.25)).frame(height: 1)
            Text("or")
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(Theme.muted)
            Rectangle().fill(Theme.muted.opacity(0.25)).frame(height: 1)
        }
    }

    private var biometricButton: some View {
        Button {
            Task { await model.authenticateWithBiometrics() }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: model.biometryIcon)
                    .font(.system(size: 22, weight: .semibold))
                Text(model.biometryLabel)
                    .font(Theme.font(.headline, weight: .bold))
            }
            .foregroundStyle(Theme.brand)
            .frame(maxWidth: .infinity)
            .frame(height: Theme.buttonHeight)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.brand.opacity(0.3), lineWidth: 1.2)
        )
    }

    private func submit() {
        focus = nil
        Task { await model.submitLogin() }
    }
}

// MARK: - Verify phone number

private struct VerifyPhoneView: View {
    @Bindable var model: AuthModel

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer(minLength: 40)

                FlyPlusLogo(size: 56)
                    .padding(.bottom, 40)

                Text("Verify your phone number")
                    .font(Theme.font(.title, weight: .black))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)

                Text("We'll send an OTP code to verify it")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 10)

                Text(model.maskedPhone)
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                    .padding(.top, 18)

                AuthPrimaryButton(title: "Send OTP", action: model.sendOTP)
                    .padding(.top, 30)

                Button {
                    model.backToLogin()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .black))
                        Text("Back to login")
                            .font(Theme.font(.subheadline, weight: .bold))
                    }
                    .foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
                .padding(.top, 18)

                Spacer(minLength: 24)

                PoweredBySGS()
                    .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.height - 80)
        }
        .scrollIndicators(.hidden)
    }
}

// MARK: - OTP

private struct OTPView: View {
    @Bindable var model: AuthModel

    @FocusState private var isCodeFocused: Bool

    private let digitCount = 6

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer(minLength: 30)

                FlyPlusLogo(size: 54)
                    .padding(.bottom, 36)

                Text("Verify your number")
                    .font(Theme.font(.title, weight: .black))
                    .foregroundStyle(.primary)

                Text("Enter the 6-digit code we sent to")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)

                Text(model.maskedPhone)
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(Theme.brand)
                    .padding(.top, 4)

                codeField
                    .padding(.top, 34)

                if let error = model.verifyError {
                    AuthErrorLabel(message: error)
                        .padding(.top, 16)
                }

                resendRow
                    .padding(.top, 22)

                AuthPrimaryButton(
                    title: "Verify",
                    isLoading: model.isVerifying,
                    isEnabled: model.otp.count == digitCount,
                    action: { Task { await model.verifyOTP() } }
                )
                .padding(.top, 26)

                Button {
                    model.backToLogin()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .black))
                        Text("Use a different account")
                            .font(Theme.font(.subheadline, weight: .bold))
                    }
                    .foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
                .padding(.top, 20)

                Spacer(minLength: 24)

                PoweredBySGS()
                    .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.height - 80)
        }
        .scrollIndicators(.hidden)
        .onAppear { isCodeFocused = true }
    }

    private var codeField: some View {
        ZStack {
            // Invisible field that owns the keyboard + SMS autofill.
            TextField("", text: $model.otp)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused($isCodeFocused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(height: 64)
                .onChange(of: model.otp) { _, newValue in
                    let filtered = String(newValue.filter(\.isNumber).prefix(digitCount))
                    if filtered != newValue {
                        model.otp = filtered
                    }
                    if filtered.count == digitCount {
                        isCodeFocused = false
                        Task { await model.verifyOTP() }
                    }
                }

            HStack(spacing: 10) {
                ForEach(0..<digitCount, id: \.self) { index in
                    OTPDigitBox(
                        digit: digit(at: index),
                        isActive: isCodeFocused && index == activeIndex
                    )
                }
            }
            .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onTapGesture { isCodeFocused = true }
        .sensoryFeedback(.success, trigger: model.step == .authenticated)
    }

    private var resendRow: some View {
        Group {
            if model.canResend {
                Button("Resend code") { model.resend() }
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(Theme.brand)
                    .buttonStyle(.plain)
            } else {
                Text("Resend code in \(model.resendSeconds)s")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .contentTransition(.numericText())
            }
        }
    }

    private var activeIndex: Int {
        min(model.otp.count, digitCount - 1)
    }

    private func digit(at index: Int) -> String {
        guard index < model.otp.count else { return "" }
        let stringIndex = model.otp.index(model.otp.startIndex, offsetBy: index)
        return String(model.otp[stringIndex])
    }
}

private struct OTPDigitBox: View {
    let digit: String
    let isActive: Bool

    var body: some View {
        Text(digit)
            .font(Theme.font(.title2, weight: .black))
            .foregroundStyle(Theme.brand)
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isActive ? Theme.brand : Color.primary.opacity(0.08), lineWidth: isActive ? 2 : 1)
            )
            .shadow(color: isActive ? Theme.brand.opacity(0.18) : .black.opacity(0.04), radius: isActive ? 10 : 5, x: 0, y: 4)
            .animation(.smooth(duration: 0.2), value: isActive)
    }
}

// MARK: - Forgot password

private struct ForgotPasswordEmailView: View {
    @Bindable var model: AuthModel

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer(minLength: 40)

                FlyPlusLogo(size: 56)
                    .padding(.bottom, 36)

                Text("Forgot password?")
                    .font(Theme.font(.title2, weight: .black))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)

                Text("Enter your account email and we'll send you a verification code to reset it.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 10)

                AuthField(label: "Email", text: $model.resetEmail, icon: "envelope.fill") {
                    TextField("you@example.com", text: $model.resetEmail)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .padding(.top, 26)

                AuthPrimaryButton(
                    title: "Send code",
                    isEnabled: model.canSendReset,
                    action: model.sendResetCode
                )
                .padding(.top, 20)

                backToLoginButton(model: model)
                    .padding(.top, 18)

                Spacer(minLength: 24)

                PoweredBySGS()
                    .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.height - 80)
        }
        .scrollIndicators(.hidden)
    }
}

private struct ForgotPasswordOTPView: View {
    @Bindable var model: AuthModel

    @FocusState private var isCodeFocused: Bool
    private let digitCount = 6

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer(minLength: 30)

                FlyPlusLogo(size: 54)
                    .padding(.bottom, 32)

                Text("Check your email")
                    .font(Theme.font(.title2, weight: .black))
                    .foregroundStyle(.primary)

                Text("Enter the 6-digit code we sent to")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)

                Text(model.resetEmail.isEmpty ? "your email" : model.resetEmail)
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(Theme.brand)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 4)

                ZStack {
                    TextField("", text: $model.otp)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .focused($isCodeFocused)
                        .foregroundStyle(.clear)
                        .tint(.clear)
                        .frame(height: 64)
                        .onChange(of: model.otp) { _, newValue in
                            let filtered = String(newValue.filter(\.isNumber).prefix(digitCount))
                            if filtered != newValue { model.otp = filtered }
                            if filtered.count == digitCount {
                                isCodeFocused = false
                                Task { await model.verifyResetCode() }
                            }
                        }

                    HStack(spacing: 10) {
                        ForEach(0..<digitCount, id: \.self) { index in
                            OTPDigitBox(
                                digit: digit(at: index),
                                isActive: isCodeFocused && index == min(model.otp.count, digitCount - 1)
                            )
                        }
                    }
                    .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .onTapGesture { isCodeFocused = true }
                .padding(.top, 30)

                if let error = model.resetError {
                    AuthErrorLabel(message: error)
                        .padding(.top, 16)
                }

                Group {
                    if model.canResend {
                        Button("Resend code") { model.resend() }
                            .font(Theme.font(.subheadline, weight: .black))
                            .foregroundStyle(Theme.brand)
                            .buttonStyle(.plain)
                    } else {
                        Text("Resend code in \(model.resendSeconds)s")
                            .font(Theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                            .contentTransition(.numericText())
                    }
                }
                .padding(.top, 22)

                AuthPrimaryButton(
                    title: "Verify",
                    isLoading: model.isProcessingReset,
                    isEnabled: model.otp.count == digitCount,
                    action: { Task { await model.verifyResetCode() } }
                )
                .padding(.top, 26)

                backToLoginButton(model: model)
                    .padding(.top, 18)

                Spacer(minLength: 24)

                PoweredBySGS()
                    .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.height - 80)
        }
        .scrollIndicators(.hidden)
        .onAppear { isCodeFocused = true }
    }

    private func digit(at index: Int) -> String {
        guard index < model.otp.count else { return "" }
        let stringIndex = model.otp.index(model.otp.startIndex, offsetBy: index)
        return String(model.otp[stringIndex])
    }
}

private struct ResetPasswordView: View {
    @Bindable var model: AuthModel

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer(minLength: 36)

                FlyPlusLogo(size: 54)
                    .padding(.bottom, 32)

                Text("Set a new password")
                    .font(Theme.font(.title2, weight: .black))
                    .foregroundStyle(.primary)

                Text("Your new password must be at least 6 characters.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)

                VStack(spacing: 14) {
                    AuthField(
                        label: "New password",
                        text: $model.newPassword,
                        icon: "lock.fill",
                        trailing: {
                            Button {
                                model.revealNewPassword.toggle()
                            } label: {
                                Image(systemName: model.revealNewPassword ? "eye.fill" : "eye.slash.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(Theme.muted)
                            }
                            .buttonStyle(.plain)
                        }
                    ) {
                        Group {
                            if model.revealNewPassword {
                                TextField("New password", text: $model.newPassword)
                            } else {
                                SecureField("New password", text: $model.newPassword)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    }

                    AuthField(label: "Confirm password", text: $model.confirmPassword, icon: "lock.rotation") {
                        Group {
                            if model.revealNewPassword {
                                TextField("Confirm password", text: $model.confirmPassword)
                            } else {
                                SecureField("Confirm password", text: $model.confirmPassword)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    }
                }
                .padding(.top, 26)

                if let error = model.resetError {
                    AuthErrorLabel(message: error)
                        .padding(.top, 16)
                }

                AuthPrimaryButton(
                    title: "Reset password",
                    isLoading: model.isProcessingReset,
                    isEnabled: model.canCompleteReset,
                    action: { Task { await model.completeReset() } }
                )
                .padding(.top, 22)

                backToLoginButton(model: model)
                    .padding(.top, 18)

                Spacer(minLength: 24)

                PoweredBySGS()
                    .padding(.bottom, 12)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.height - 80)
        }
        .scrollIndicators(.hidden)
    }
}

private struct ResetPasswordSuccessView: View {
    @Bindable var model: AuthModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Theme.success.opacity(0.14))
                    .frame(width: 110, height: 110)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 54, weight: .bold))
                    .foregroundStyle(Theme.success)
            }

            Text("Password reset")
                .font(Theme.font(.title, weight: .black))
                .foregroundStyle(.primary)
                .padding(.top, 24)

            Text("Your password has been updated. Sign in with your new password.")
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 10)
                .padding(.horizontal, 12)

            AuthPrimaryButton(title: "Back to login", action: model.backToLoginFromReset)
                .padding(.top, 32)

            Spacer()

            PoweredBySGS()
                .padding(.bottom, 16)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
    }
}

@ViewBuilder
private func backToLoginButton(model: AuthModel) -> some View {
    Button {
        model.backToLoginFromReset()
    } label: {
        HStack(spacing: 6) {
            Image(systemName: "chevron.left")
                .font(.system(size: 12, weight: .black))
            Text("Back to login")
                .font(Theme.font(.subheadline, weight: .bold))
        }
        .foregroundStyle(Theme.muted)
    }
    .buttonStyle(.plain)
}

// MARK: - Shared field chrome

private struct AuthField<Content: View, Trailing: View>: View {
    let label: String
    @Binding var text: String
    let icon: String
    @ViewBuilder var trailing: Trailing
    @ViewBuilder var content: Content

    init(
        label: String,
        text: Binding<String>,
        icon: String,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.label = label
        self._text = text
        self.icon = icon
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.brand)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(Theme.font(size: 11, weight: .bold))
                    .foregroundStyle(Theme.muted)
                content
                    .font(Theme.font(.callout, weight: .semibold))
                    .foregroundStyle(.primary)
                    .tint(Theme.brand)
            }

            trailing
        }
        .padding(.horizontal, 16)
        .frame(height: 62)
        .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.9), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.05), radius: 12, x: 0, y: 6)
    }
}

private struct AuthErrorLabel: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 14, weight: .bold))
            Text(message)
                .font(Theme.font(.caption, weight: .bold))
        }
        .foregroundStyle(Theme.rejected)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    AuthGateView()
}
