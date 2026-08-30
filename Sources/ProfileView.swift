import SwiftUI

struct ProfileView: View {
    @State private var email = "yybouhamed@gmail.com"
    @State private var mobileNumber = "+971 586 272 193"
    @State private var dateOfBirth = "1994/2/16"
    @State private var editingField: EditableProfileField?
    @State private var showsPasswordSheet = false
    @State private var showsHelpCenter = false
    @State private var showsSignOutConfirmation = false
    @State private var showsDeleteAccountConfirmation = false
    @State private var successFeedback = ""
    @State private var showsSuccessTooltip = false
    @State private var emailNotificationsEnabled = true
    @State private var smsNotificationsEnabled = false
    @State private var selectedLanguage: AppLanguage = .english
    @State private var gender = "Female"
    @State private var nationality = "Pakistan"
    @State private var isEditingProfile = false

    private let genderOptions = ["Female", "Male", "Other"]
    private let nationalityOptions = ["Pakistan", "Algeria", "Saudi Arabia", "United Arab Emirates", "Egypt", "India", "Philippines", "United Kingdom", "Other"]

    private var personalInfo: [ProfileInfoRowData] {
        [
            .init(icon: "envelope.fill", title: "Email", value: email, actionTitle: "Edit", editableField: .email),
            .init(icon: "phone.fill", title: "Mobile Number", value: mobileNumber, actionTitle: "Edit", editableField: .mobile),
            .init(icon: "calendar", title: "Date of Birth", value: dateOfBirth, actionTitle: "Edit", editableField: .dateOfBirth)
        ]
    }

    private let identificationInfo: [ProfileInfoRowData] = [
        .init(icon: "person.text.rectangle.fill", title: "Identification Type", value: "National ID"),
        .init(icon: "globe.europe.africa.fill", title: "Nationality", value: "Algerian")
    ]

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(alignment: .center) {
                        Text("Profile")
                            .font(Theme.font(.largeTitle, weight: .black))
                            .foregroundStyle(.primary)

                        Spacer()

                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                isEditingProfile.toggle()
                            }
                        } label: {
                            Image(systemName: isEditingProfile ? "checkmark" : "pencil")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(Theme.brand)
                                .frame(width: 44, height: 44)
                                .background(.white.opacity(0.8), in: Circle())
                                .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(isEditingProfile ? "Finish editing profile" : "Edit profile")
                    }
                    .padding(.top, 4)

                    profileHeader
                    personalInformation
                    identificationInformation
                    appSettings
                    accountActions
                }
                .padding(.horizontal, 20)
                .padding(.top, 0)
                .padding(.bottom, 112)
                .responsiveContentWidth()
            }
            .scrollIndicators(.hidden)
            .background(Theme.canvas.ignoresSafeArea())
            .successToast(isPresented: $showsSuccessTooltip, message: successFeedback)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editingField) { field in
                EditProfileFieldSheet(field: field, value: currentValue(for: field)) { newValue in
                    update(field, with: newValue)
                }
            }
            .sheet(isPresented: $showsPasswordSheet) {
                UpdatePasswordSheet {
                    showSuccessTooltip("Password changed successfully")
                }
                .presentationDetents([.height(430)])
                .presentationDragIndicator(.visible)
                .presentationBackground(.white)
            }
            .fullScreenCover(isPresented: $showsHelpCenter) {
                HelpCenterView {
                    showsHelpCenter = false
                }
            }
            .confirmationDialog(
                "Sign out of Fly+ Agent?",
                isPresented: $showsSignOutConfirmation,
                titleVisibility: .visible
            ) {
                Button("Sign Out", role: .destructive) {}
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You will need to sign in again before accepting new luggage tasks.")
            }
            .confirmationDialog(
                "Delete your account?",
                isPresented: $showsDeleteAccountConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete Account", role: .destructive) {}
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently removes your profile, task history, and custody records. This action can't be undone.")
            }
        }
    }

    private func currentValue(for field: EditableProfileField) -> String {
        switch field {
        case .email:
            email
        case .mobile:
            mobileNumber
        case .dateOfBirth:
            dateOfBirth
        }
    }

    private func update(_ field: EditableProfileField, with value: String) {
        switch field {
        case .email:
            email = value
            showSuccessTooltip("Email changed successfully")
        case .mobile:
            mobileNumber = value
            showSuccessTooltip("Phone number changed successfully")
        case .dateOfBirth:
            dateOfBirth = value
            showSuccessTooltip("Date of birth changed successfully")
        }
    }

    private func showSuccessTooltip(_ message: String) {
        successFeedback = message
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            showsSuccessTooltip = true
        }
    }

    private var profileHeader: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 16) {
                ZStack(alignment: .bottomTrailing) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0x60C7F1), Color(hex: 0x23C083)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )

                        Text("HT")
                            .font(Theme.font(size: 24, weight: .black))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 72, height: 72)

                    if isEditingProfile {
                    Menu {
                        Button {
                        } label: {
                            Label("Take Photo", systemImage: "camera.fill")
                        }

                        Button {
                        } label: {
                            Label("Choose from Library", systemImage: "photo.on.rectangle.angled")
                        }

                        Button(role: .destructive) {
                        } label: {
                            Label("Remove Photo", systemImage: "trash.fill")
                        }
                    } label: {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Theme.brand, in: Circle())
                            .overlay(Circle().stroke(.white, lineWidth: 3))
                    }
                    .menuStyle(.button)
                    .accessibilityLabel("Change profile photo")
                    }
                }

                VStack(alignment: .leading, spacing: 7) {
                    Text("Hina Tariq")
                        .font(Theme.font(.title2, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Text("h.tariq@mailahoy.com")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 0)
            }
        }
        .padding(18)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.82), lineWidth: 1)
        )
    }

    private var personalInformation: some View {
        ProfileSection(title: "Personal Information") {
            VStack(spacing: 0) {
                ForEach(personalInfo) { row in
                    ProfileInfoRow(row: row, showsEditAction: isEditingProfile) {
                        if let field = row.editableField {
                            editingField = field
                        }
                    }
                    Divider().padding(.leading, 54)
                }

                ProfilePickerRow(
                    icon: "person.fill",
                    title: "Gender",
                    selection: $gender,
                    options: genderOptions,
                    showsEditAction: isEditingProfile
                )

                Divider().padding(.leading, 54)

                ProfilePickerRow(
                    icon: "globe.europe.africa.fill",
                    title: "Nationality",
                    selection: $nationality,
                    options: nationalityOptions,
                    showsEditAction: isEditingProfile
                )
            }
        }
    }

    private var identificationInformation: some View {
        ProfileSection(title: "Identification Information") {
            VStack(spacing: 0) {
                ForEach(identificationInfo) { row in
                    ProfileInfoRow(row: row)
                    if row.id != identificationInfo.last?.id {
                        Divider().padding(.leading, 54)
                    }
                }
            }
        }
    }

    private var appSettings: some View {
        ProfileSection(title: "App Setting") {
            VStack(spacing: 0) {
                ProfileToggleRow(
                    icon: "envelope.badge.fill",
                    title: "Email Notifications",
                    isOn: $emailNotificationsEnabled
                )
                Divider().padding(.leading, 54)
                ProfileToggleRow(
                    icon: "message.badge.fill",
                    title: "SMS Notification",
                    isOn: $smsNotificationsEnabled
                )
                Divider().padding(.leading, 54)
                ProfileLanguageRow(selectedLanguage: $selectedLanguage)
            }
        }
    }

    private var accountActions: some View {
        ProfileSection(title: "Account") {
            VStack(spacing: 0) {
                ProfileActionRow(icon: "lock.rotation", title: "Update Password", tint: Theme.brand) {
                    showsPasswordSheet = true
                }
                Divider().padding(.leading, 54)
                ProfileActionRow(icon: "lifepreserver.fill", title: "Help Center", tint: Theme.brand) {
                    showsHelpCenter = true
                }
                Divider().padding(.leading, 54)
                ProfileActionRow(icon: "rectangle.portrait.and.arrow.right", title: "Sign Out", tint: Theme.rejected) {
                    showsSignOutConfirmation = true
                }
                Divider().padding(.leading, 54)
                ProfileActionRow(icon: "trash.fill", title: "Delete Account", tint: Theme.rejected) {
                    showsDeleteAccountConfirmation = true
                }
            }
        }
    }
}

private enum EditableProfileField: String, Identifiable {
    case email
    case mobile
    case dateOfBirth

    var id: String { rawValue }

    var title: String {
        switch self {
        case .email:
            "Email"
        case .mobile:
            "Mobile Number"
        case .dateOfBirth:
            "Date of Birth"
        }
    }

    var icon: String {
        switch self {
        case .email:
            "envelope.fill"
        case .mobile:
            "phone.fill"
        case .dateOfBirth:
            "calendar"
        }
    }

    var keyboard: UIKeyboardType {
        switch self {
        case .email:
            .emailAddress
        case .mobile:
            .phonePad
        case .dateOfBirth:
            .default
        }
    }

    var requiresOTP: Bool {
        self == .email || self == .mobile
    }

    var detailHelpText: String {
        switch self {
        case .email:
            "We will send an OTP to your new email address."
        case .mobile:
            "Choose your country code, then confirm with an OTP."
        case .dateOfBirth:
            "Make sure this matches your official account details."
        }
    }

    func otpHelpText(destination: String) -> String {
        switch self {
        case .email:
            "OTP sent to \(destination). Enter it to confirm your email."
        case .mobile:
            "OTP sent to \(destination). Enter it to confirm your number."
        case .dateOfBirth:
            ""
        }
    }
}

private enum EditProfileStep {
    case details
    case otp
}

private enum AppLanguage: String, CaseIterable, Identifiable {
    case arabic = "Arabic"
    case english = "English"

    var id: String { rawValue }
}

private struct CountryCode: Identifiable, Hashable {
    let id: String
    let name: String
    let flag: String
    let dialCode: String

    static let all: [CountryCode] = [
        .init(id: "ae", name: "United Arab Emirates", flag: "AE", dialCode: "+971"),
        .init(id: "dz", name: "Algeria", flag: "DZ", dialCode: "+213"),
        .init(id: "pk", name: "Pakistan", flag: "PK", dialCode: "+92"),
        .init(id: "sa", name: "Saudi Arabia", flag: "SA", dialCode: "+966"),
        .init(id: "qa", name: "Qatar", flag: "QA", dialCode: "+974"),
        .init(id: "kw", name: "Kuwait", flag: "KW", dialCode: "+965"),
        .init(id: "gb", name: "United Kingdom", flag: "GB", dialCode: "+44"),
        .init(id: "us", name: "United States", flag: "US", dialCode: "+1")
    ]

    static func matching(_ dialCode: String) -> CountryCode {
        all.first { $0.dialCode == dialCode } ?? all[0]
    }
}

private struct ProfileInfoRowData: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let value: String
    var actionTitle: String?
    var editableField: EditableProfileField?
}

private struct ProfileSection<Content: View>: View {
    let title: String
    var actionTitle: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(.primary)

                Spacer()

                if let actionTitle {
                    Button(actionTitle) {}
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .foregroundStyle(Theme.brand)
                        .buttonStyle(.plain)
                }
            }

            content
                .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(.white.opacity(0.82), lineWidth: 1)
                )
        }
    }
}

/// Row whose value is edited via a native iOS dropdown menu (gender, nationality).
private struct ProfilePickerRow: View {
    let icon: String
    let title: String
    @Binding var selection: String
    let options: [String]
    var showsEditAction = false

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.brand)
                .frame(width: 36, height: 36)
                .background(Theme.brand.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)

                Text(selection)
                    .font(Theme.font(.subheadline, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }

            Spacer(minLength: 10)

            if showsEditAction {
                Menu {
                    Picker(title, selection: $selection) {
                        ForEach(options, id: \.self) { option in
                            Text(option).tag(option)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text("Edit")
                            .font(Theme.font(.subheadline, weight: .bold))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(Theme.brand)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

private struct ProfileInfoRow: View {
    let row: ProfileInfoRowData
    var successValue = false
    var showsEditAction = false
    var action: () -> Void = {}

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: row.icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(successValue ? Theme.success : Theme.brand)
                .frame(width: 36, height: 36)
                .background((successValue ? Theme.success : Theme.brand).opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(row.title)
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)

                Text(row.value)
                    .font(Theme.font(.subheadline, weight: .bold))
                    .foregroundStyle(successValue ? Theme.success : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }

            Spacer(minLength: 10)

            if showsEditAction, let actionTitle = row.actionTitle {
                Button(action: action) {
                    Text(actionTitle)
                        .font(Theme.font(.subheadline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

private struct ProfileActionRow: View {
    let icon: String
    let title: String
    let tint: Color
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            HStack(spacing: 13) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                    .background(tint.opacity(0.12), in: Circle())

                Text(title)
                    .font(Theme.font(.subheadline, weight: .bold))
                    .foregroundStyle(title == "Sign Out" ? tint : .primary)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
    }
}

private struct ProfileToggleRow: View {
    let icon: String
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.brand)
                .frame(width: 36, height: 36)
                .background(Theme.brand.opacity(0.12), in: Circle())

            Text(title)
                .font(Theme.font(.subheadline, weight: .bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            Spacer(minLength: 10)

            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .tint(Theme.brand)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

private struct ProfileLanguageRow: View {
    @Binding var selectedLanguage: AppLanguage

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: "globe")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.brand)
                .frame(width: 36, height: 36)
                .background(Theme.brand.opacity(0.12), in: Circle())

            Text("Change Language")
                .font(Theme.font(.subheadline, weight: .bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            Spacer(minLength: 8)

            Menu {
                Picker("Change Language", selection: $selectedLanguage) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.rawValue).tag(language)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(selectedLanguage.rawValue)
                        .font(Theme.font(.subheadline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.brand)
                }
                .padding(.horizontal, 12)
                .frame(height: 34)
                .glassEffect(.regular.interactive(), in: .capsule)
            }
            .menuStyle(.button)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

private struct EditProfileFieldSheet: View {
    @Environment(\.dismiss) private var dismiss

    let field: EditableProfileField
    let value: String
    let onSave: (String) -> Void

    @State private var draftValue: String
    @State private var selectedCountry: CountryCode
    @State private var selectedDate: Date
    @State private var otpCode = ""
    @State private var step: EditProfileStep = .details
    @State private var detent: PresentationDetent

    init(field: EditableProfileField, value: String, onSave: @escaping (String) -> Void) {
        self.field = field
        self.value = value
        self.onSave = onSave
        let mobileParts = ProfilePhoneFormatter.parts(from: value)
        _draftValue = State(initialValue: field == .mobile ? mobileParts.number : value)
        _selectedCountry = State(initialValue: CountryCode.matching(mobileParts.countryCode))
        _selectedDate = State(initialValue: ProfileDateFormatter.date(from: value) ?? .now)
        _detent = State(initialValue: .height(EditProfileFieldSheet.detailsHeight(for: field)))
    }

    /// Height that snugly fits the details step for each field (no empty space).
    static func detailsHeight(for field: EditableProfileField) -> CGFloat {
        if field == .dateOfBirth { return 420 }
        if field == .mobile { return 300 }
        return 270
    }

    private static let otpHeight: CGFloat = 360

    private var detentSet: Set<PresentationDetent> {
        if field == .dateOfBirth { return [.height(420)] }
        return [.height(EditProfileFieldSheet.detailsHeight(for: field)), .height(EditProfileFieldSheet.otpHeight)]
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 22) {
                header

                if step == .details {
                    detailsContent
                } else {
                    otpContent
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .background(Color.white.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(primaryActionTitle) {
                        handlePrimaryAction()
                    }
                    .fontWeight(.bold)
                    .disabled(isSaveDisabled)
                }
            }
        }
        .presentationDetents(detentSet, selection: $detent)
        .presentationDragIndicator(.visible)
        .presentationBackground(.white)
        .onChange(of: step) { _, newStep in
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                detent = .height(newStep == .otp
                    ? EditProfileFieldSheet.otpHeight
                    : EditProfileFieldSheet.detailsHeight(for: field))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: step == .details ? field.icon : "lock.shield.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.brand)
                .frame(width: 42, height: 42)
                .background(Theme.brand.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(step == .details ? "Update \(field.title)" : "Confirm \(field.title)")
                    .font(Theme.font(.headline, weight: .bold))
                Text(step == .details ? field.detailHelpText : field.otpHelpText(destination: pendingValue))
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    @ViewBuilder
    private var detailsContent: some View {
        if field == .dateOfBirth {
            DatePicker(
                "Date of Birth",
                selection: $selectedDate,
                in: ...Date(),
                displayedComponents: .date
            )
            .datePickerStyle(.wheel)
            .labelsHidden()
            .frame(maxWidth: .infinity)
        } else if field == .mobile {
            VStack(alignment: .leading, spacing: 12) {
                Text("Phone Number")
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)

                HStack(spacing: 10) {
                    countryCodePicker

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Mobile")
                            .font(Theme.font(size: 11, weight: .bold))
                            .foregroundStyle(Theme.muted)

                        TextField("586 272 193", text: $draftValue)
                            .keyboardType(.phonePad)
                            .font(Theme.font(.body, weight: .bold))
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity)
                    .frame(height: 64)
                    .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        } else {
            TextField(field.title, text: $draftValue)
                .keyboardType(field.keyboard)
                .textInputAutocapitalization(field == .email ? .never : .words)
                .disableAutocorrection(true)
                .font(Theme.font(.body, weight: .semibold))
                .padding(.horizontal, 16)
                .frame(height: 54)
                .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private var countryCodePicker: some View {
        Menu {
            ForEach(CountryCode.all) { country in
                Button {
                    selectedCountry = country
                } label: {
                    HStack {
                        Text("\(country.flag) \(country.name) \(country.dialCode)")
                        if selectedCountry == country {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Code")
                    .font(Theme.font(size: 11, weight: .bold))
                    .foregroundStyle(Theme.muted)

                HStack(spacing: 5) {
                    Text(selectedCountry.flag)
                    Text(selectedCountry.dialCode)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }
                .font(Theme.font(.body, weight: .bold))
                .foregroundStyle(.primary)
            }
            .padding(.horizontal, 14)
            .frame(width: 126, height: 64, alignment: .leading)
            .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var otpContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Verification Code")
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(Theme.muted)

            ProfileOTPField(code: $otpCode)

            Button("Resend OTP") {}
                .font(Theme.font(.subheadline, weight: .bold))
                .foregroundStyle(Theme.brand)
                .buttonStyle(.plain)
        }
    }

    private var pendingValue: String {
        if field == .dateOfBirth {
            return ProfileDateFormatter.string(from: selectedDate)
        }

        if field == .mobile {
            return ProfilePhoneFormatter.combined(countryCode: selectedCountry.dialCode, number: draftValue)
        }

        return draftValue
    }

    private func handlePrimaryAction() {
        if field == .dateOfBirth {
            onSave(pendingValue)
            dismiss()
            return
        }

        if step == .details {
            otpCode = ""
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                step = .otp
            }
            return
        }

        onSave(pendingValue)
        dismiss()
    }

    private var primaryActionTitle: String {
        if step == .details && field.requiresOTP {
            return "Send OTP"
        }

        if step == .otp {
            return "Confirm"
        }

        return "Save"
    }

    private var isSaveDisabled: Bool {
        if field == .dateOfBirth {
            return false
        }

        if step == .otp {
            return otpCode.trimmingCharacters(in: .whitespacesAndNewlines).count < 4
        }

        return draftValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

private struct UpdatePasswordSheet: View {
    @Environment(\.dismiss) private var dismiss

    let onSave: () -> Void

    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var showsPasswords = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 12) {
                    Image(systemName: "lock.rotation")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 42, height: 42)
                        .background(Theme.brand.opacity(0.12), in: Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Update Password")
                            .font(Theme.font(.headline, weight: .bold))
                        Text("Use at least 8 characters and confirm the new password.")
                            .font(Theme.font(.caption, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    PasswordInputField(
                        title: "Current Password",
                        text: $currentPassword,
                        isVisible: showsPasswords
                    )

                    PasswordInputField(
                        title: "New Password",
                        text: $newPassword,
                        isVisible: showsPasswords
                    )

                    PasswordInputField(
                        title: "Confirm Password",
                        text: $confirmPassword,
                        isVisible: showsPasswords
                    )
                }

                Toggle("Show passwords", isOn: $showsPasswords)
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .tint(Theme.brand)

                if !confirmPassword.isEmpty && newPassword != confirmPassword {
                    Label("Passwords do not match", systemImage: "exclamationmark.circle.fill")
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.rejected)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .background(Color.white.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(isSaveDisabled)
                }
            }
        }
    }

    private var isSaveDisabled: Bool {
        currentPassword.isEmpty ||
            newPassword.count < 8 ||
            confirmPassword.isEmpty ||
            newPassword != confirmPassword
    }
}

private struct ProfileOTPField: View {
    @Binding var code: String
    var digits = 6

    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused($isFocused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .onChange(of: code) { _, newValue in
                    code = String(newValue.filter(\.isNumber).prefix(digits))
                }

            HStack(spacing: 10) {
                ForEach(0..<digits, id: \.self) { index in
                    digitBox(index)
                }
            }
            .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onAppear { isFocused = true }
    }

    private func digitBox(_ index: Int) -> some View {
        let characters = Array(code)
        let character = index < characters.count ? String(characters[index]) : ""
        let isActive = index == characters.count

        return Text(character)
            .font(Theme.font(.title2, weight: .black))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isActive && isFocused ? Theme.brand : .clear, lineWidth: 2)
            )
    }
}

private struct PasswordInputField: View {
    let title: String
    @Binding var text: String
    let isVisible: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Theme.font(size: 11, weight: .bold))
                .foregroundStyle(Theme.muted)

            Group {
                if isVisible {
                    TextField(title, text: $text)
                } else {
                    SecureField(title, text: $text)
                }
            }
            .textContentType(.password)
            .font(Theme.font(.body, weight: .bold))
        }
        .padding(.horizontal, 14)
        .frame(height: 64)
        .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private enum ProfileDateFormatter {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy/M/d"
        return formatter
    }()

    static func date(from value: String) -> Date? {
        formatter.date(from: value)
    }

    static func string(from date: Date) -> String {
        formatter.string(from: date)
    }
}

private enum ProfilePhoneFormatter {
    static func parts(from value: String) -> (countryCode: String, number: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let pieces = trimmed.split(separator: " ", maxSplits: 1).map(String.init)

        guard let first = pieces.first, first.hasPrefix("+") else {
            return ("+971", trimmed)
        }

        return (first, pieces.count > 1 ? pieces[1] : "")
    }

    static func combined(countryCode: String, number: String) -> String {
        let cleanedCode = countryCode.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedCode = cleanedCode.hasPrefix("+") ? cleanedCode : "+\(cleanedCode)"
        let cleanedNumber = number.trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(normalizedCode) \(cleanedNumber)"
    }
}

#Preview {
    ProfileView()
}
