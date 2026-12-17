import SwiftUI

/// Artwork and title in the top 61.8% of the screen, actions in the bottom 38.2%.
struct SignInView: View {
    @Bindable var session: SessionViewModel

    var body: some View {
        GeometryReader { screen in
            ScrollView {
                VStack(spacing: 0) {
                    intro.frame(minHeight: screen.size.height * Golden.major)
                    actions.frame(minHeight: screen.size.height * Golden.minor, alignment: .top)
                }
                .padding(.horizontal, Spacing.l)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color(.systemBackground))
        .alert("Couldn't sign in", isPresented: $session.signInFailed) {
        } message: {
            Text("Check your connection and try again. You only need signal to sign in, not to log visits.")
        }
    }

    private var intro: some View {
        VStack(spacing: Spacing.xl) {
            Spacer(minLength: Spacing.l)
            artwork
            VStack(spacing: Spacing.s) {
                Text("Shop Visits").font(.largeTitle.bold())
                Text("Log every visit, with or without signal.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            Spacer(minLength: Spacing.l)
        }
    }

    private var artwork: some View {
        RoundedRectangle(cornerRadius: Radius.card)
            .fill(Color.brand.gradient)
            .overlay {
                GoldenSpiral()
                    .stroke(Color.onBrand.opacity(0.35), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            .overlay {
                Image(systemName: "storefront.fill")
                    .font(.system(size: Spacing.xxl))
                    .foregroundStyle(Color.onBrand)
            }
            .clipShape(.rect(cornerRadius: Radius.card))
            .aspectRatio(Golden.ratio, contentMode: .fit)
            .frame(maxWidth: 320)
            .accessibilityHidden(true)
    }

    private var actions: some View {
        VStack(spacing: Spacing.m) {
            if session.isDemo {
                Button("Try the demo") { Task { await session.signIn() } }
                    .buttonStyle(.primary)
                Text("No account needed. Visits go to a fake server on this phone.")
            } else {
                Button("Continue with Google") { Task { await session.signIn() } }
                    .buttonStyle(GoogleButtonStyle())
                Text("You need signal to sign in once. After that, the app works offline.")
            }
            if session.isSigningIn { ProgressView() }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .disabled(session.isSigningIn)
        .padding(.vertical, Spacing.l)
    }
}
