//
//  OnboardingContainerView.swift
//  Attunetion
//
//  Created for onboarding experience
//

import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#endif

/// Watch setup and the optional feature tour available in Help.
struct OnboardingContainerView: View {
    @Environment(\.modelContext) private var modelContext
    #if os(watchOS)
    @State private var watchSaveError: String?
    #endif
    @State private var currentPage = 0
    @StateObject private var themeManager: AppThemeManager
    @StateObject private var animationSpeedManager = AnimationSpeedManager.shared
    
    var onComplete: (() -> Void)?
    
    // Computed property to determine the last page index
    private var lastPageIndex: Int {
        #if os(iOS)
        return 3
        #else
        return 2
        #endif
    }
    
    init(onComplete: (() -> Void)? = nil) {
        self.onComplete = onComplete
        // Initialize theme manager - will be updated with modelContext in onAppear
        _themeManager = StateObject(wrappedValue: AppThemeManager())
    }
    
    var body: some View {
        #if os(watchOS)
        NavigationStack {
            List {
                Section("Set your first intention") {
                    ForEach(ExampleIntention.examples.prefix(3), id: \.text) { example in
                        Button(example.text) {
                            do {
                                try IntentionRepository(modelContext: modelContext).create(
                                    Intention(text: example.text, scope: example.scope, date: Date())
                                )
                                completeOnboarding()
                            } catch {
                                watchSaveError = error.localizedDescription
                            }
                        }
                    }
                }
                Button("Skip", action: completeOnboarding)
            }
            .navigationTitle("Welcome to Attunetion")
            .alert("Could Not Save Intention", isPresented: Binding(
                get: { watchSaveError != nil }, set: { if !$0 { watchSaveError = nil } }
            )) {
                Button("OK") { watchSaveError = nil }
            } message: {
                Text(watchSaveError ?? "")
            }
        }
        #else
        ZStack {
            // Custom background using theme
            AppBackground(themeManager: themeManager)
            
            // Page content
            TabView(selection: $currentPage) {
                WelcomePage(
                    onContinue: nextPage,
                    onSkip: completeOnboarding
                )
                .environmentObject(themeManager)
                .tag(0)
                
                HowItWorksPage(
                    onContinue: nextPage,
                    onSkip: completeOnboarding
                )
                .environmentObject(themeManager)
                .tag(1)
                
                #if os(iOS)
                WidgetSetupPage(
                    onContinue: nextPage,
                    onSkip: completeOnboarding
                )
                .environmentObject(themeManager)
                .tag(2)
                #endif
                
                NotificationPermissionPage(
                    onContinue: nextPage,
                    onSkip: completeOnboarding
                )
                .environmentObject(themeManager)
                .tag(lastPageIndex)
            }
            #if os(iOS) || os(watchOS)
            .tabViewStyle(.page(indexDisplayMode: .never))
            #elseif os(macOS)
            // macOS: Use automatic style but disable swipe gestures
            // Navigation is handled via the page indicator clicks
            .tabViewStyle(.automatic)
            #else
            .tabViewStyle(.page)
            #endif
            .animation(animationSpeedManager.easeInOut(duration: 0.3), value: currentPage)

            
            // Page indicator overlay - positioned at bottom center
            // macOS uses a different, more desktop-appropriate indicator
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    #if os(macOS)
                    MacOSPageIndicator(
                        currentPage: currentPage,
                        pageCount: lastPageIndex + 1,
                        themeManager: themeManager
                    )
                    #else
                    OnboardingPageIndicator(
                        currentPage: currentPage,
                        pageCount: lastPageIndex + 1,
                        themeManager: themeManager
                    )
                    #endif
                    Spacer()
                }
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            // Update theme manager with model context
            themeManager.userPreferencesRepository = UserPreferencesRepository(modelContext: modelContext)
            themeManager.loadThemePreference()
            
        }
        #endif
    }
    
    func nextPage() {
        let nextPageIndex = currentPage + 1
        
        if nextPageIndex <= lastPageIndex {
            animationSpeedManager.withAnimation(0.3) {
                currentPage = nextPageIndex
            }
        } else {
            completeOnboarding()
        }
    }
    
    func completeOnboarding() {
        OnboardingManager.shared.completeOnboarding()
        onComplete?()
    }
    
}

#Preview {
    OnboardingContainerView()
}
