import SwiftUI

/// The lock overlay UI: blur background with centered unlock card.
/// Touch ID triggers automatically on appear — no user interaction needed for the happy path.
struct LockOverlayView: View {
    let appName: String
    let bundleIdentifier: String
    let isPrimary: Bool
    let onDismiss: () -> Void

    @State private var isVisible = false
    @State private var showPasswordInput = false
    @State private var authState: AuthState = .authenticating
    @State private var errorMessage: String?

    private enum AuthState {
        case authenticating
        case waitingForUser
    }

    var body: some View {
        ZStack {
            // Blur background
            BlurView(material: .hudWindow, blendingMode: .behindWindow)
                .ignoresSafeArea()

            // Dark tint
            Color.black.opacity(0.4)
                .ignoresSafeArea()

            Group {
                if !isPrimary {
                    secondaryScreenCard
                } else if showPasswordInput {
                    PasswordInputView(
                        onSuccess: {
                            onDismiss()
                        },
                        onCancel: {
                            showPasswordInput = false
                        }
                    )
                    .transition(.opacity)
                } else {
                    unlockCard
                }
            }
            .scaleEffect(isVisible ? 1.0 : 0.9)
            .opacity(isVisible ? 1.0 : 0.0)

            // Ways out that never unlock, on every screen and in every state:
            // the protected app is hidden or quit and stays locked.
            VStack {
                Spacer()
                HStack(spacing: 16) {
                    ExitButton(title: "Masquer \(appName)", icon: "eye.slash") {
                        OverlayWindowService.shared.leaveLocked()
                    }
                    ExitButton(title: "Quitter \(appName)", icon: "xmark.circle") {
                        OverlayWindowService.shared.quitLockedApp()
                    }
                }
                .padding(.bottom, 64)
            }
            .opacity(isVisible ? 1.0 : 0.0)
        }
        .onAppear {
            withAnimation(BonsoirNonAnimations.overlayAppear) {
                isVisible = true
            }
            // Only the primary screen triggers Touch ID (prevents duplicate system prompts)
            if isPrimary {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    attemptTouchID()
                }
            }
        }
    }

    /// Main card on the primary screen: Touch ID, then password fallback.
    private var unlockCard: some View {
        VStack(spacing: 20) {
            AppIconView(bundleIdentifier: bundleIdentifier, size: 64)

            Text("\(appName) est verrouillé")
                .font(BonsoirNonTypography.largeTitle)
                .foregroundColor(BonsoirNonColors.textPrimary)

            if authState == .authenticating {
                // Touch ID in progress
                ProgressView()
                    .controlSize(.regular)
                    .padding(.top, 4)

                Text("Authentification…")
                    .font(BonsoirNonTypography.body)
                    .foregroundColor(BonsoirNonColors.textSecondary)
            } else {
                // Touch ID failed or cancelled — show options
                if let errorMessage {
                    Text(errorMessage)
                        .font(BonsoirNonTypography.caption)
                        .foregroundColor(BonsoirNonColors.error)
                }

                PrimaryButton("Réessayer", icon: "touchid") {
                    attemptTouchID()
                }
                .padding(.top, 4)

                SecondaryButton("Utiliser le mot de passe") {
                    OverlayWindowService.shared.enableKeyboardInput()
                    withAnimation(BonsoirNonAnimations.standard) {
                        showPasswordInput = true
                    }
                }
            }

            // Dev mode skip button
            #if DEBUG
            Button("Passer (dev)") {
                onDismiss()
            }
            .font(BonsoirNonTypography.caption)
            .foregroundColor(BonsoirNonColors.error)
            .padding(.top, 8)
            #endif
        }
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(BonsoirNonColors.cardDark)
                .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
        )
    }

    /// Other screens: no authentication here (it happens on the primary screen).
    private var secondaryScreenCard: some View {
        VStack(spacing: 16) {
            AppIconView(bundleIdentifier: bundleIdentifier, size: 64)

            Text("\(appName) est verrouillé")
                .font(BonsoirNonTypography.largeTitle)
                .foregroundColor(BonsoirNonColors.textPrimary)

            Text("Déverrouillez-le sur l’écran principal.")
                .font(BonsoirNonTypography.body)
                .foregroundColor(BonsoirNonColors.textSecondary)
        }
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(BonsoirNonColors.cardDark)
                .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
        )
    }

    private func attemptTouchID() {
        authState = .authenticating
        errorMessage = nil

        // Lower overlay level and pass through mouse so system Touch ID dialog gets full focus
        OverlayWindowService.shared.setTouchIDMode(true)

        AuthenticationService.shared.authenticateWithTouchID(
            reason: "Déverrouiller \(appName)"
        ) { result in
            // Restore overlay level and mouse capture
            OverlayWindowService.shared.setTouchIDMode(false)

            switch result {
            case .success:
                ActivityLog.shared.record(.unlockTouchID, app: appName)
                onDismiss()
            case .failure(let error):
                ActivityLog.shared.record(.touchIDFailed, app: appName)
                authState = .waitingForUser
                errorMessage = error.localizedDescription
            case .cancelled:
                authState = .waitingForUser
            }
        }
    }
}

/// Large, clearly visible button to leave the lock screen without unlocking.
private struct ExitButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                Text(title)
                    .font(BonsoirNonTypography.button)
            }
            .foregroundColor(BonsoirNonColors.textPrimary)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                Capsule().fill(Color.white.opacity(0.14))
            )
            .overlay(
                Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
