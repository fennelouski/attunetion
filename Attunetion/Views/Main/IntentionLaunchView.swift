import SwiftData
import SwiftUI

#if os(iOS)
struct IntentionLaunchView: View {
    @Binding var pendingURL: URL?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var themeManager: AppThemeManager
    @Query private var intentions: [Intention]
    @State private var showsOnboarding: Bool?
    @State private var launchProgress = 0.0
    @State private var launchFinished = false

    private var needsOnboarding: Bool {
        intentions.isEmpty && _intentions.fetchError == nil
    }

    var body: some View {
        ZStack {
            AppBackground(themeManager: themeManager)

            if showsOnboarding ?? needsOnboarding {
                OnboardingContainerView {
                    withAnimation(routeAnimation) { showsOnboarding = false }
                }
                .transition(.opacity)
                .zIndex(1)
            } else {
                IntentionsListView(pendingURL: $pendingURL)
                    .transition(.identity)
            }
        }
        .overlay {
            if !launchFinished && !reduceMotion {
                LaunchArtwork(progress: launchProgress)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: needsOnboarding, initial: true) { wasEmpty, isEmpty in
            if showsOnboarding == nil {
                showsOnboarding = isEmpty
                OnboardingManager.shared.setModelContext(modelContext)
                if !isEmpty, _intentions.fetchError == nil, !OnboardingManager.shared.hasCompletedOnboarding {
                    OnboardingManager.shared.completeOnboarding()
                }
            } else if !wasEmpty && isEmpty {
                withAnimation(routeAnimation) { showsOnboarding = true }
            }
        }
        .onAppear {
            guard !launchFinished, launchProgress == 0 else { return }
            if reduceMotion {
                launchFinished = true
                return
            }

            // Reveal the live destination immediately while the artwork settles.
            withAnimation(.linear(duration: 1.7), completionCriteria: .removed) {
                launchProgress = 1
            } completion: {
                launchFinished = true
            }
        }
    }

    private var routeAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.28)
    }
}

private struct LaunchArtwork: View, Animatable {
    private static let accent = AppTheme.ocean.lightAccent.toSwiftUIColor()
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let arrival = easedProgress(from: 0, to: 0.12)
        let release = easedProgress(from: 0.11, to: 0.34)
        let reveal = easedProgress(from: 0, to: 0.43)
        let settle = easedProgress(from: 0.25, to: 1)

        ZStack {
            // The same asset backs the system launch screen.
            Color("LaunchBackground")
                .opacity(0.84 * (1 - reveal) + 0.16 * (1 - settle))

            ZStack {
                Circle()
                    .strokeBorder(Self.accent.opacity(0.25), lineWidth: 1)
                    .frame(width: 104, height: 104)
                    .scaleEffect(0.78 + 0.82 * release)
                    .opacity(1 - release)

                Circle()
                    .strokeBorder(Self.accent.opacity(0.45), lineWidth: 1)
                    .frame(width: 78, height: 78)
                    .scaleEffect(0.84 + 0.42 * release)

                Image(systemName: "target")
                    .font(.system(size: 46, weight: .ultraLight))
                    .foregroundStyle(Self.accent)
                    .scaleEffect(0.9 + 0.18 * release)
            }
            .opacity(arrival * (1 - release))
            .offset(y: -18 * release)
        }
        .ignoresSafeArea()
    }

    private func easedProgress(from start: Double, to end: Double) -> Double {
        let fraction = min(max((progress - start) / (end - start), 0), 1)
        return fraction * fraction * (3 - 2 * fraction)
    }
}
#endif
