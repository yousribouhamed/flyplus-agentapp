import SwiftUI

// MARK: - Pricing
//
// Tiered and VAT-included, mirroring the Customer App's `BagPricing` and the
// Admin Portal: first 125 · second 55 · each additional 35 (SAR).
// A flat `bags × rate` is wrong — always compute the tiers, and charge the
// difference between the new and current totals.

enum BagQtyPricing {
    static func total(for bags: Int) -> Int {
        guard bags > 0 else { return 0 }
        var total = 125
        if bags >= 2 { total += 55 }
        if bags > 2 { total += (bags - 2) * 35 }
        return total
    }

    /// What the passenger pays to go from `current` to `updated` bags.
    static func incremental(from current: Int, to updated: Int) -> Int {
        max(0, total(for: updated) - total(for: current))
    }
}

// MARK: - Reasons

enum BagQtyRejectReason: String, CaseIterable, Identifiable {
    case capacity = "Insufficient vehicle capacity"
    case requirements = "Bag does not meet service requirements"
    case other = "Other – specify reason"

    var id: String { rawValue }
    var needsComment: Bool { self == .other }
}

enum BagQtyFewerReason: String, CaseIterable, Identifiable {
    case fewerThanBooked = "Customer has fewer bags than originally booked"
    case notReady = "Bag not ready at pickup"
    case declined = "Customer decided not to hand over the bag"
    case handledSeparately = "Bag already checked in / handled separately"
    case bookedIncorrectly = "Booking quantity entered incorrectly"
    case other = "Other – specify reason"

    var id: String { rawValue }
    var needsComment: Bool { self == .other }
}

// MARK: - Result handed back to the pickup screen

struct BagQtyResult {
    /// Extra bags accepted *and paid for*. Only these proceed to bag tags.
    var acceptedExtras = 0
    /// Bags booked but never handed over. Recorded, never refunded.
    var notHandedOver = 0
    /// Copy for the success toast.
    var message = ""
}

// MARK: - Sheet

/// Driver-side bag quantity reconciliation at pickup.
///
/// Booked vs presented splits into three cases — same (continue), more (accept,
/// charge, wait for payment) and fewer (reason + passenger OTP). Mirrors the
/// baggage-management brief; the ledger rule is that the originally booked
/// quantity is never overwritten, only adjusted by signed deltas.
struct DriverBagQuantitySheet: View {
    let bookedCount: Int
    let onFinish: (BagQtyResult) -> Void
    let onClose: () -> Void

    private enum Step {
        case count           // booked vs presented
        case acceptExtras    // how many extras can be taken
        case rejectReason    // why the rest can't be taken
        case extraDetails    // weight + photo per accepted extra
        case extraReview     // charge + send payment link
        case awaitingPayment // waiting for customer payment
        case paymentDone     // payment received
        case skipConfirm     // protected skip confirmation
        case alreadyPaid     // guard: paid before skip confirmed
        case fewerReason
        case fewerConfirm
        case otp
    }

    @State private var step: Step = .count
    @State private var presented: Int
    @State private var accepted = 0
    @State private var rejectReason: BagQtyRejectReason?
    @State private var rejectComment = ""
    @State private var weights: [String] = []
    @State private var photos: [Bool] = []
    @State private var paymentSettled = false
    @State private var fewerReason: BagQtyFewerReason?
    @State private var fewerComment = ""
    @State private var otpCode = ""

    init(bookedCount: Int, onFinish: @escaping (BagQtyResult) -> Void, onClose: @escaping () -> Void) {
        self.bookedCount = bookedCount
        self.onFinish = onFinish
        self.onClose = onClose
        _presented = State(initialValue: bookedCount)
    }

    private var extras: Int { max(0, presented - bookedCount) }
    private var missing: Int { max(0, bookedCount - presented) }
    private var rejected: Int { max(0, extras - accepted) }
    private var charge: Int { BagQtyPricing.incremental(from: bookedCount, to: bookedCount + accepted) }

    private var detentHeight: CGFloat {
        switch step {
        case .count: 470
        case .acceptExtras: rejected > 0 ? 470 : 430
        case .rejectReason: rejectReason?.needsComment == true ? 520 : 430
        case .extraDetails: 300 + CGFloat(max(accepted, 1)) * 86
        case .extraReview: 470
        case .awaitingPayment: 470
        case .paymentDone: 400
        case .skipConfirm: 400
        case .alreadyPaid: 370
        case .fewerReason: fewerReason?.needsComment == true ? 800 : 730
        case .fewerConfirm: 500
        case .otp: 470
        }
    }

    var body: some View {
        Group {
            switch step {
            case .count: countStep
            case .acceptExtras: acceptExtrasStep
            case .rejectReason: rejectReasonStep
            case .extraDetails: extraDetailsStep
            case .extraReview: extraReviewStep
            case .awaitingPayment: awaitingPaymentStep
            case .paymentDone: paymentDoneStep
            case .skipConfirm: skipConfirmStep
            case .alreadyPaid: alreadyPaidStep
            case .fewerReason: fewerReasonStep
            case .fewerConfirm: fewerConfirmStep
            case .otp: otpStep
            }
        }
        .presentationDetents([.height(detentHeight)])
        .animation(.smooth(duration: 0.25), value: step)
    }

    // MARK: Step — booked vs presented

    private var countStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            header(
                icon: "suitcase.rolling.fill",
                title: "Verify bag quantity",
                subtitle: "Count the bags the passenger is handing over and match them to the booking."
            )

            VStack(spacing: 10) {
                BagQtyStatRow(title: "Booked bags", value: "\(bookedCount)")

                VStack(alignment: .leading, spacing: 12) {
                    Text("Actual bags presented")
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.muted)

                    BagQtyStepper(value: $presented, range: 0...(bookedCount + 8))
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            differenceNote

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                ghostButton("Cancel", action: onClose)
                primaryButton(countActionTitle) { advanceFromCount() }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var differenceNote: some View {
        if extras > 0 {
            BagQtyNote(
                tint: Theme.warning,
                icon: "plus.circle.fill",
                text: "\(extras) extra bag\(extras == 1 ? "" : "s") presented. Extra bags need payment before they can be collected."
            )
        } else if missing > 0 {
            BagQtyNote(
                tint: Theme.rejected,
                icon: "exclamationmark.triangle.fill",
                text: "\(missing) booked bag\(missing == 1 ? "" : "s") not presented. Passenger verification is required to record this."
            )
        } else {
            BagQtyNote(
                tint: Theme.success,
                icon: "checkmark.seal.fill",
                text: "Quantity matches the booking. Continue with the normal pickup."
            )
        }
    }

    private var countActionTitle: String {
        if extras > 0 { return "Accept extra bags" }
        if missing > 0 { return "Record missing bags" }
        return "Continue pickup"
    }

    private func advanceFromCount() {
        if extras > 0 {
            accepted = extras
            syncExtraDetailFields()
            step = .acceptExtras
        } else if missing > 0 {
            step = .fewerReason
        } else {
            onFinish(BagQtyResult(message: "Bag quantity verified"))
        }
    }

    // MARK: Step — how many extras can be accepted

    private var acceptExtrasStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            header(
                icon: "plus.circle.fill",
                title: "Extra bags to accept",
                subtitle: "Take only what the vehicle can safely carry. The rest stay with the passenger."
            )

            VStack(spacing: 10) {
                BagQtyStatRow(title: "Extra bags presented", value: "\(extras)")

                VStack(alignment: .leading, spacing: 12) {
                    Text("Extra bags you can accept")
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.muted)
                    BagQtyStepper(value: $accepted, range: 0...extras)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                if rejected > 0 {
                    BagQtyNote(
                        tint: Theme.warning,
                        icon: "info.circle.fill",
                        text: "\(rejected) bag\(rejected == 1 ? "" : "s") will not be accepted — a reason is required."
                    )
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                ghostButton("Back") { step = .count }
                primaryButton("Continue", isEnabled: accepted > 0 || rejected > 0) {
                    syncExtraDetailFields()
                    if rejected > 0 { step = .rejectReason }
                    else { step = .extraDetails }
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Step — reason the rest can't be taken

    private var rejectReasonStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "xmark.circle.fill",
                title: "Why can't they be accepted?",
                subtitle: "\(rejected) extra bag\(rejected == 1 ? "" : "s") will be left with the passenger."
            )

            VStack(spacing: 8) {
                ForEach(BagQtyRejectReason.allCases) { reason in
                    BagQtyReasonRow(title: reason.rawValue, isSelected: rejectReason == reason) {
                        rejectReason = reason
                    }
                }
            }

            if rejectReason?.needsComment == true {
                BagQtyCommentField(text: $rejectComment, placeholder: "Add a short comment")
            }

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                ghostButton("Back") { step = .acceptExtras }
                primaryButton("Continue", isEnabled: canContinueReject) {
                    if accepted > 0 { step = .extraDetails }
                    else { onFinish(BagQtyResult(message: "Extra bags declined")) }
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var canContinueReject: Bool {
        guard let reason = rejectReason else { return false }
        return !reason.needsComment || !rejectComment.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: Step — weight + photo per accepted extra

    private var extraDetailsStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "scalemass.fill",
                title: "Weigh and photograph",
                subtitle: "Every accepted extra bag needs a weight and a photo before charging."
            )

            VStack(spacing: 10) {
                ForEach(0..<accepted, id: \.self) { index in
                    BagQtyExtraBagRow(
                        index: index,
                        weight: bindingForWeight(index),
                        hasPhoto: bindingForPhoto(index)
                    )
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                ghostButton("Back") { step = rejected > 0 ? .rejectReason : .acceptExtras }
                primaryButton("Review charge", isEnabled: extraDetailsComplete) { step = .extraReview }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var extraDetailsComplete: Bool {
        guard accepted > 0 else { return false }
        for index in 0..<accepted {
            let weight = index < weights.count ? weights[index] : ""
            let photo = index < photos.count ? photos[index] : false
            if weight.trimmingCharacters(in: .whitespaces).isEmpty || !photo { return false }
        }
        return true
    }

    // MARK: Step — charge review + payment link

    private var extraReviewStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "link",
                title: "Send payment link",
                subtitle: "One link covers every accepted extra bag."
            )

            VStack(spacing: 0) {
                BagQtyLineRow(title: "Booked bags", value: "\(bookedCount)")
                Divider().opacity(0.5)
                BagQtyLineRow(title: "Extra bags accepted", value: "\(accepted)")
                Divider().opacity(0.5)
                BagQtyLineRow(title: "New total", value: "\(bookedCount + accepted)")
                Divider().opacity(0.5)
                BagQtyLineRow(title: "Additional amount", value: "SAR \(charge)", isHighlighted: true)
            }
            .padding(.horizontal, 16)
            .background(Theme.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            BagQtyNote(
                tint: Theme.brand,
                icon: "info.circle.fill",
                text: "Extra bags can only be collected once payment is completed. No passenger OTP is required."
            )

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                ghostButton("Back") { step = .extraDetails }
                primaryButton("Send link") { step = .awaitingPayment }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Step — waiting for payment

    private var awaitingPaymentStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "clock.badge.exclamationmark.fill",
                tint: Theme.warning,
                title: "Waiting for customer payment",
                subtitle: "Additional bags can only be collected after payment is completed."
            )

            VStack(spacing: 0) {
                BagQtyLineRow(title: "Extra bags", value: "\(accepted)")
                Divider().opacity(0.5)
                BagQtyLineRow(title: "Additional amount", value: "SAR \(charge)")
                Divider().opacity(0.5)
                BagQtyLineRow(title: "Payment status", value: "Waiting for payment", isPending: true)
            }
            .padding(.horizontal, 16)
            .background(Theme.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            Spacer(minLength: 0)

            VStack(spacing: 10) {
                primaryButton("Check payment status") {
                    paymentSettled = true
                    step = .paymentDone
                }
                ghostButton("Skip extra bags", tint: Theme.rejected) {
                    step = paymentSettled ? .alreadyPaid : .skipConfirm
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Step — payment received

    private var paymentDoneStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "checkmark.seal.fill",
                tint: Theme.success,
                title: "Payment received",
                subtitle: "The additional baggage has been confirmed. You can proceed with baggage collection."
            )

            BagQtyNote(
                tint: Theme.success,
                icon: "tag.fill",
                text: "\(accepted) extra bag\(accepted == 1 ? "" : "s") will continue to bag-tag generation with the original bags."
            )

            Spacer(minLength: 0)

            primaryButton("Continue") {
                onFinish(
                    BagQtyResult(
                        acceptedExtras: accepted,
                        message: "Extra bags confirmed"
                    )
                )
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Step — protected skip

    private var skipConfirmStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "xmark.octagon.fill",
                tint: Theme.rejected,
                title: "Skip extra bags?",
                subtitle: "The extra bags will not be collected and the pending payment will be cancelled. The pickup will continue with the originally booked bags."
            )

            Spacer(minLength: 0)

            VStack(spacing: 10) {
                primaryButton("Keep waiting") { step = .awaitingPayment }
                ghostButton("Confirm skip", tint: Theme.rejected) {
                    // Payment may have landed while this confirmation was open.
                    if paymentSettled {
                        step = .alreadyPaid
                    } else {
                        onFinish(BagQtyResult(message: "Extra bags skipped"))
                    }
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Step — guard: already paid

    private var alreadyPaidStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "checkmark.circle.fill",
                tint: Theme.success,
                title: "Payment already completed",
                subtitle: "The additional baggage payment has been completed and the extra bags can no longer be skipped."
            )

            Spacer(minLength: 0)

            primaryButton("Continue") { step = .paymentDone }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Step — fewer bags reason

    private var fewerReasonStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "exclamationmark.triangle.fill",
                tint: Theme.warning,
                title: "Fewer bags presented",
                subtitle: "Record why the passenger is handing over fewer bags than booked."
            )

            VStack(spacing: 0) {
                BagQtyLineRow(title: "Booked bags", value: "\(bookedCount)")
                Divider().opacity(0.5)
                BagQtyLineRow(title: "Presented bags", value: "\(presented)")
                Divider().opacity(0.5)
                BagQtyLineRow(title: "Not handed over", value: "\(missing)", isHighlighted: true)
            }
            .padding(.horizontal, 16)
            .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(spacing: 8) {
                ForEach(BagQtyFewerReason.allCases) { reason in
                    BagQtyReasonRow(title: reason.rawValue, isSelected: fewerReason == reason) {
                        fewerReason = reason
                    }
                }
            }

            if fewerReason?.needsComment == true {
                BagQtyCommentField(text: $fewerComment, placeholder: "Add a short comment")
            }

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                ghostButton("Back") { step = .count }
                primaryButton("Continue", isEnabled: canContinueFewer) { step = .fewerConfirm }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var canContinueFewer: Bool {
        guard let reason = fewerReason else { return false }
        return !reason.needsComment || !fewerComment.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: Step — confirm fewer bags

    private var fewerConfirmStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "exclamationmark.octagon.fill",
                tint: Theme.rejected,
                title: "Confirm fewer bags?",
                subtitle: "\(missing) bag\(missing == 1 ? "" : "s") will be marked as Not Handed Over. No refund or app credit will be provided. This action cannot be undone."
            )

            VStack(spacing: 0) {
                BagQtyLineRow(title: "Not handed over", value: "\(missing)")
                Divider().opacity(0.5)
                BagQtyLineRow(title: "Reason", value: shortReason, isCompact: true)
            }
            .padding(.horizontal, 16)
            .background(Theme.rejected.opacity(0.07), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            BagQtyNote(
                tint: Theme.brand,
                icon: "lock.shield.fill",
                text: "Passenger verification is required to continue."
            )

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                ghostButton("Back") { step = .fewerReason }
                primaryButton("Send OTP") {
                    otpCode = ""
                    step = .otp
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var shortReason: String {
        guard let fewerReason else { return "—" }
        return fewerReason == .other ? rejectCommentFallback : fewerReason.rawValue
    }

    private var rejectCommentFallback: String {
        let trimmed = fewerComment.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "Other" : trimmed
    }

    // MARK: Step — passenger OTP

    private var otpStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            header(
                icon: "lock.shield.fill",
                title: "Passenger verification required",
                subtitle: "An OTP has been sent to the passenger. Enter the OTP to confirm the bags that will not be collected."
            )

            BagQtyOTPField(code: $otpCode)

            Button("Resend OTP") {}
                .font(Theme.font(.subheadline, weight: .bold))
                .foregroundStyle(Theme.brand)
                .buttonStyle(.plain)

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                ghostButton("Back") { step = .fewerConfirm }
                primaryButton("Verify OTP", isEnabled: otpCode.count == 6) {
                    onFinish(
                        BagQtyResult(
                            notHandedOver: missing,
                            message: "Baggage quantity updated"
                        )
                    )
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // MARK: Shared pieces

    private func header(icon: String, tint: Color = Theme.brand, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 42, height: 42)
                .background(tint.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
    }

    private func primaryButton(_ title: String, isEnabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(isEnabled ? .white : Color.primary.opacity(0.4))
                .frame(maxWidth: .infinity)
                .frame(height: Theme.buttonHeight)
                .background(
                    isEnabled ? Theme.brand : Theme.muted.opacity(0.28),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }

    private func ghostButton(_ title: String, tint: Color = Theme.brand, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.font(.headline, weight: .bold))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.buttonHeight)
                .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func syncExtraDetailFields() {
        if weights.count < accepted { weights += Array(repeating: "", count: accepted - weights.count) }
        if photos.count < accepted { photos += Array(repeating: false, count: accepted - photos.count) }
    }

    private func bindingForWeight(_ index: Int) -> Binding<String> {
        Binding(
            get: { index < weights.count ? weights[index] : "" },
            set: { newValue in
                syncExtraDetailFields()
                if index < weights.count { weights[index] = newValue }
            }
        )
    }

    private func bindingForPhoto(_ index: Int) -> Binding<Bool> {
        Binding(
            get: { index < photos.count ? photos[index] : false },
            set: { newValue in
                syncExtraDetailFields()
                if index < photos.count { photos[index] = newValue }
            }
        )
    }
}

// MARK: - Pickup entry point

/// Sits at the top of the pickup screen: the driver reconciles the physical
/// bags against the booking before anything else happens.
struct DriverBagQuantityCard: View {
    let bookedCount: Int
    let acceptedExtras: Int
    let notHandedOver: Int
    let isVerified: Bool
    let action: () -> Void

    private var finalCount: Int { bookedCount + acceptedExtras - notHandedOver }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: isVerified ? "checkmark.seal.fill" : "suitcase.rolling.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(isVerified ? Theme.success : Theme.brand)
                    .frame(width: 44, height: 44)
                    .background((isVerified ? Theme.success : Theme.brand).opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(isVerified ? "Bag quantity verified" : "Verify bag quantity")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text(isVerified
                         ? "Collecting \(finalCount) bag\(finalCount == 1 ? "" : "s")."
                         : "Count the bags presented before you start scanning.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                BagQtyChip(label: "Booked", value: "\(bookedCount)", tint: Theme.brand)
                if acceptedExtras > 0 {
                    BagQtyChip(label: "Extra", value: "+\(acceptedExtras)", tint: Theme.success)
                }
                if notHandedOver > 0 {
                    BagQtyChip(label: "Not handed over", value: "−\(notHandedOver)", tint: Theme.rejected)
                }
                Spacer(minLength: 0)
            }

            Button(action: action) {
                Text(isVerified ? "Review quantity" : "Verify quantity")
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(isVerified ? Theme.brand : .white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        isVerified ? Theme.brand.opacity(0.10) : Theme.brand,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
    }
}

private struct BagQtyChip: View {
    let label: String
    let value: String
    let tint: Color

    var body: some View {
        HStack(spacing: 5) {
            Text(value)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(tint)
            Text(label)
                .font(Theme.font(size: 11, weight: .bold))
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(tint.opacity(0.10), in: Capsule())
    }
}

// MARK: - Small components

private struct BagQtyStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 16) {
            stepButton(icon: "minus", isEnabled: value > range.lowerBound) {
                value = max(range.lowerBound, value - 1)
            }

            Text("\(value)")
                .font(Theme.font(.title2, weight: .black))
                .foregroundStyle(.primary)
                .frame(minWidth: 46)
                .contentTransition(.numericText())

            stepButton(icon: "plus", isEnabled: value < range.upperBound) {
                value = min(range.upperBound, value + 1)
            }

            Spacer(minLength: 0)

            Image(systemName: "suitcase.rolling.fill")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.brand.opacity(0.6))
        }
    }

    private func stepButton(icon: String, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(isEnabled ? Theme.brand : Theme.muted.opacity(0.5))
                .frame(width: 38, height: 38)
                .background(.white, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

private struct BagQtyStatRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(Theme.muted)
            Spacer()
            Text(value)
                .font(Theme.font(.title3, weight: .black))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct BagQtyLineRow: View {
    let title: String
    let value: String
    var isHighlighted = false
    var isPending = false
    var isCompact = false

    var body: some View {
        HStack(alignment: .top) {
            Text(title)
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(Theme.muted)
            Spacer(minLength: 12)
            Text(value)
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(isHighlighted ? Theme.brand : (isPending ? Theme.warning : .primary))
                .multilineTextAlignment(.trailing)
                .lineLimit(isCompact ? 2 : 1)
        }
        .padding(.vertical, 13)
    }
}

private struct BagQtyNote: View {
    let tint: Color
    let icon: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
            Text(text)
                .font(Theme.font(.caption, weight: .semibold))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Matches the app's established reason-picker rows (plain text, tinted on select).
private struct BagQtyReasonRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(isSelected ? Theme.brand : .primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 14)
                .padding(.horizontal, 16)
                .background(
                    isSelected ? Theme.brand.opacity(0.10) : Color(hex: 0xF3F4F7),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.brand, lineWidth: isSelected ? 1.6 : 0)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct BagQtyCommentField: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .lineLimit(2...3)
            .font(Theme.font(.subheadline, weight: .semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct BagQtyExtraBagRow: View {
    let index: Int
    @Binding var weight: String
    @Binding var hasPhoto: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Extra bag \(index + 1)")
                    .font(Theme.font(size: 11, weight: .bold))
                    .foregroundStyle(Theme.muted)

                HStack(spacing: 6) {
                    TextField("0.0", text: $weight)
                        .keyboardType(.decimalPad)
                        .font(Theme.font(.body, weight: .bold))
                        .frame(width: 62)
                    Text("kg")
                        .font(Theme.font(.subheadline, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 64)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            Button {
                hasPhoto.toggle()
            } label: {
                Image(systemName: hasPhoto ? "checkmark.circle.fill" : "camera.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(hasPhoto ? .white : Theme.brand)
                    .frame(width: 64, height: 64)
                    .background(
                        hasPhoto ? Theme.success : Theme.brand.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(hasPhoto ? "Photo added for extra bag \(index + 1)" : "Add photo for extra bag \(index + 1)")
        }
    }
}

private struct BagQtyOTPField: View {
    @Binding var code: String
    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused($isFocused)
                .opacity(0.001)
                .onChange(of: code) { _, newValue in
                    let digits = newValue.filter(\.isNumber)
                    code = String(digits.prefix(6))
                }

            HStack(spacing: 9) {
                ForEach(0..<6, id: \.self) { index in
                    let characters = Array(code)
                    let isFilled = index < characters.count
                    Text(isFilled ? String(characters[index]) : "")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Theme.brand, lineWidth: isFilled ? 1.4 : 0)
                        )
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }
        }
        .onAppear { isFocused = true }
    }
}
