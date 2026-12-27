import SwiftUI

/// Password fallback input view shown in the lock overlay.
struct PasswordInputView: View {
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var shakeOffset: CGFloat = 0
    @FocusState private var fieldFocused: Bool

    let onSuccess: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Mot de passe")
                .font(BonsoirNonTypography.title)
                .foregroundColor(BonsoirNonColors.textPrimary)

            SecureField("Mot de passe", text: $password)
                .textFieldStyle(.roundedBorder)
                .frame(width: 240)
                .focused($fieldFocused)
                .onSubmit { verifyPassword() }
                .offset(x: shakeOffset)

            if let errorMessage {
                Text(errorMessage)
                    .font(BonsoirNonTypography.caption)
                    .foregroundColor(BonsoirNonColors.error)
            }

            HStack(spacing: 12) {
                Button("Annuler") {
                    onCancel()
                }

                PrimaryButton("Déverrouiller") {
                    verifyPassword()
                }
            }
        }
        .padding(32)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(BonsoirNonColors.cardDark)
                .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
        )
        .onExitCommand { onCancel() }
        .onAppear {
            // Put the cursor in the field as soon as the password view shows.
            // Short delay: the overlay window must become key first.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                fieldFocused = true
            }
        }
    }

    private func verifyPassword() {
        let result = AuthenticationService.shared.authenticateWithPassword(password)

        switch result {
        case .success:
            ActivityLog.shared.record(.unlockPassword, app: OverlayWindowService.shared.currentAppName)
            onSuccess()
        case .failure(let error):
            if case .tooManyAttempts = error {
                ActivityLog.shared.record(.passwordLockedOut, app: OverlayWindowService.shared.currentAppName)
            } else {
                ActivityLog.shared.record(.wrongPassword, app: OverlayWindowService.shared.currentAppName)
            }
            errorMessage = error.localizedDescription
            password = ""
            triggerShake()
            fieldFocused = true
        case .cancelled:
            break
        }
    }

    private func triggerShake() {
        withAnimation(Animation.default.speed(4)) {
            shakeOffset = 10
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(Animation.default.speed(4)) {
                shakeOffset = -10
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(Animation.default.speed(4)) {
                shakeOffset = 0
            }
        }
    }
}
