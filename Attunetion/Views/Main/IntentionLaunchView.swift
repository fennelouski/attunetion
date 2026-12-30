import SwiftData
import SwiftUI

#if os(iOS)
struct IntentionLaunchView: View {
    @Binding var pendingURL: URL?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Query private var intentions: [Intention]
    @Query private var preferences: [UserPreferences]
    @State private var showsComposer: Bool?
    @State private var draft = ""

    private var isEmpty: Bool {
        intentions.isEmpty && _intentions.fetchError == nil
    }

    var body: some View {
        Group {
            if showsComposer ?? (isEmpty && preferences.first?.onboardingCompleted != true && !hasPendingLink) {
                FirstIntentionPage(draft: $draft) {
                    OnboardingManager.shared.completeOnboarding()
                    showLibrary()
                }
                .transition(.opacity)
            } else {
                IntentionsListView(pendingURL: $pendingURL)
            }
        }
        .onChange(of: isEmpty, initial: true) { _, empty in
            let onboarding = OnboardingManager.shared
            if showsComposer == nil {
                onboarding.setModelContext(modelContext)
                showsComposer = empty && !onboarding.hasCompletedOnboarding && !hasPendingLink
                if !empty, _intentions.fetchError == nil, !onboarding.hasCompletedOnboarding {
                    onboarding.completeOnboarding()
                }
            } else if empty {
                // A cleared library starts fresh, even if a previous visit was skipped.
                onboarding.resetOnboarding()
                withAnimation(routeAnimation) { showsComposer = true }
            } else if draft.isEmpty {
                // iCloud may have delivered the library after the first frame.
                showLibrary()
            }
        }
        .onChange(of: preferences.first?.onboardingCompleted) { previous, current in
            if previous == true && current == nil && isEmpty { showsComposer = true }
        }
        .onChange(of: pendingURL) {
            if hasPendingLink && showsComposer == true && draft.isEmpty { showLibrary() }
        }
    }

    private var hasPendingLink: Bool {
        guard let pendingURL else { return false }
        return IntentionLink(url: pendingURL) != nil
    }

    private func showLibrary() {
        draft = ""
        withAnimation(routeAnimation) { showsComposer = false }
    }

    private var routeAnimation: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.24)
    }
}
#endif
