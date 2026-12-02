//
//  IntentionGuideView.swift
//  Attunetion
//
//  Created for interactive intention creation guide
//

import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#endif

/// Interactive guide that walks users through creating good intentions
struct IntentionGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #if os(iOS)
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var isShortContent = false
    #endif
    @EnvironmentObject var themeManager: AppThemeManager
    @StateObject private var animationSpeedManager = AnimationSpeedManager.shared
    
    @State private var viewModel: IntentionsViewModel
    @State private var defaultThemeId: UUID?
    @State private var defaultFont: String?
    
    @State private var currentStep = 0
    @State private var monthlyIntention: String = ""
    @State private var weeklyIntention: String = ""
    @State private var dailyIntention: String = ""
    @State private var seasonalIntention: String = ""
    @State private var yearlyIntention: String = ""
    @State private var showingNewIntention = false
    @State private var newIntentionScope: IntentionScope = .day
    @State private var newIntentionText: String = ""
    @State private var lightbulbIconIndex = 0
    @State private var calendarIconIndex = 0
    @State private var weeklyIconIndex = 0
    @State private var dailyIconIndex = 0
    
    private let weeklyIcons = ["7.lane", "7.square", "7.circle", "7.square.fill", "7.circle.fill"]
    @State private var goodExampleIndex = 0
    @State private var badExampleIndex = 0
    @State private var lastGoodTapTime: Date?
    @State private var lastBadTapTime: Date?
    @State private var quickIdeasPageIndex: [IntentionScope: Int] = [.month: 0, .week: 0, .day: 0]
    @State private var quickIdeasPages: [IntentionScope: [[String]]] = [:]
    @State private var selectedIntentionPack: IntentionPack? = nil
    @State private var showingAIGenerator = false
    @State private var showingPackPreview: IntentionPack? = nil
    @State private var saveError: String?
    @State private var generatedScopes: Set<IntentionScope> = []
    @ObservedObject private var backendHealth = BackendHealthManager.shared
    
    // Optional callback when intentions are created through the guide
    var onIntentionsCreated: (() -> Void)? = nil
    
    init(modelContext: ModelContext, onIntentionsCreated: (() -> Void)? = nil) {
        _viewModel = State(initialValue: IntentionsViewModel(modelContext: modelContext))
        let preferences = UserPreferencesRepository(modelContext: modelContext).getPreferences()
        let themes = ThemeRepository(modelContext: modelContext)
        _defaultThemeId = State(initialValue: preferences?.defaultThemeId.flatMap { themes.getTheme(byId: $0)?.id })
        _defaultFont = State(initialValue: preferences?.defaultFont)
        _quickIdeasPages = State(initialValue: [:])
        _quickIdeasPageIndex = State(initialValue: [.month: 0, .week: 0, .day: 0])
        self.onIntentionsCreated = onIntentionsCreated
    }
    
    private let lightbulbIcons = ["lightbulb", "lightbulb.min", "lightbulb.max", "lightbulb.max.fill", "lightbulb.min.fill", "lightbulb.fill"]
    
    private var goodExamples: [String] {
        [
            String(localized: "Practice gratitude by reflecting on what I'm thankful for"),
            String(localized: "Move my body regularly throughout the week"),
            String(localized: "End my day with reading"),
            String(localized: "Connect with friends and family daily"),
            String(localized: "Start each morning with intention"),
            String(localized: "Focus on what matters most before distractions"),
            String(localized: "Connect with nature during breaks"),
            String(localized: "Create space for reflection each evening"),
            String(localized: "Show kindness to others"),
            String(localized: "Be fully present with my partner"),
            String(localized: "Stay open to learning and new ideas"),
            String(localized: "Return to my breath when I feel stressed")
        ]
    }
    
    private var badExamples: [String] {
        [
            String(localized: "Be happy"),
            String(localized: "Work harder"),
            String(localized: "Be better"),
            String(localized: "Do more"),
            String(localized: "Change everything"),
            String(localized: "Fix my life"),
            String(localized: "Stop being lazy"),
            String(localized: "Be perfect"),
            String(localized: "Never make mistakes"),
            String(localized: "Always be positive"),
            String(localized: "Have no stress"),
            String(localized: "Be successful")
        ]
    }
    
    private var steps: [GuideStep] {
        [
            GuideStep(
                title: String(localized: "What Makes a Good Intention?"),
                description: String(localized: "Intentions are personal commitments that guide your actions. They work best when they're:\n\n  • Specific and actionable\n  • Positive and meaningful to you\n  • Realistic for the timeframe\n  • Focused on what you can control"),
                icon: "lightbulb.fill",
                showExamples: true
            ),
            GuideStep(
                title: String(localized: "Set Your Monthly Intention"),
                description: String(localized: "Think big picture. What do you want to focus on this month? This is your overarching theme that guides your weekly and daily intentions."),
                icon: "calendar",
                scope: .month,
                placeholder: String(localized: "e.g., Build healthier habits")
            ),
            GuideStep(
                title: String(localized: "Set Your Weekly Intention"),
                description: String(localized: "Break down your monthly intention into weekly focus. What will you prioritize this week?"),
                icon: "calendar.badge.clock",
                scope: .week,
                placeholder: String(localized: "e.g., Move my body regularly")
            ),
            GuideStep(
                title: String(localized: "Set Your Daily Intention"),
                description: String(localized: "Make it present and meaningful today. What will you focus on today?"),
                icon: "sun.max.fill",
                scope: .day,
                placeholder: String(localized: "e.g., Move my body")
            ),
            GuideStep(
                title: String(localized: "You're All Set!"),
                description: String(localized: "Your intentions are ready to save. After saving, they will appear on your home screen, where you can edit them anytime."),
                icon: "checkmark.circle.fill",
                isComplete: true
            )
        ]
    }
    
    private var currentGuideStep: GuideStep {
        steps[currentStep]
    }
    
    private var progress: Double {
        Double(currentStep + 1) / Double(steps.count)
    }

    private var isShortViewport: Bool {
        #if os(iOS)
        verticalSizeClass == .compact || isShortContent
        #else
        false
        #endif
    }

    private var actionLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground(themeManager: themeManager)
                
                VStack(spacing: 0) {
                    // Progress bar
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor().opacity(0.2))
                            
                            Rectangle()
                                .fill(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                                .frame(width: geometry.size.width * progress)
                        }
                    }
                    .frame(height: 4)
                    #if os(macOS)
                    .padding(.top, 20)
                    #endif
                    
                    // Content with gradient fade
                    ZStack {
                        FadedScrollView(themeManager: themeManager) {
                            VStack(spacing: 32) {
                            // Icon and title
                            VStack(spacing: 16) {
                                if currentStep == 0 {
                                    AnimatedLightbulbIcon(
                                        iconIndex: lightbulbIconIndex,
                                        icon: lightbulbIcons[lightbulbIconIndex],
                                        themeManager: themeManager,
                                        colorScheme: colorScheme
                                    )
                                } else if currentStep == 1 {
                                    // Monthly intention step - use calendar icons
                                    AnimatedCalendarIcon(
                                        iconIndex: calendarIconIndex,
                                        themeManager: themeManager,
                                        colorScheme: colorScheme
                                    )
                                } else if currentStep == 2 {
                                    // Weekly intention step - use 7-based icons
                                    AnimatedWeeklyIcon(
                                        iconIndex: weeklyIconIndex,
                                        icon: weeklyIcons[weeklyIconIndex],
                                        themeManager: themeManager,
                                        colorScheme: colorScheme
                                    )
                                } else if currentStep == 3 {
                                    // Daily intention step - use sunrise/sunset icons
                                    AnimatedDailyIcon(
                                        iconIndex: dailyIconIndex,
                                        themeManager: themeManager,
                                        colorScheme: colorScheme
                                    )
                                } else {
                                    Image(systemName: currentGuideStep.icon)
                                        .font(.system(size: 64, weight: .ultraLight))
                                        .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                                        .frame(width: 64, height: 64)
                                }
                                
                                Text(currentGuideStep.title)
                                    .font(.title2.weight(.light))
                                    .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                
                                Text(currentGuideStep.description)
                                    .font(.subheadline)
                                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                                    .multilineTextAlignment(.center)
                                    .lineSpacing(4)
                                    .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 16 : 32)
                            }
                            .padding(.top, 40)
                            
                            // Examples (for step 0)
                            if currentStep == 0 && currentGuideStep.showExamples {
                                VStack(alignment: .leading, spacing: 16) {
                                    InteractiveExampleCard(
                                        themeManager: themeManager,
                                        title: String(localized: "Good Example"),
                                        examples: goodExamples,
                                        currentIndex: $goodExampleIndex,
                                        lastTapTime: $lastGoodTapTime,
                                        isGood: true
                                    )
                                    
                                    InteractiveExampleCard(
                                        themeManager: themeManager,
                                        title: String(localized: "Too Vague"),
                                        examples: badExamples,
                                        currentIndex: $badExampleIndex,
                                        lastTapTime: $lastBadTapTime,
                                        isGood: false
                                    )
                                }
                                .padding(.horizontal, 40)
                            }
                            
                            // Intention input (for steps 1-3)
                            if let scope = currentGuideStep.scope, currentStep >= 1 && currentStep <= 3 {
                                VStack(spacing: 16) {
                                    TextField(
                                        currentGuideStep.placeholder ?? String(localized: "Enter your intention..."),
                                        text: bindingForScope(scope),
                                        axis: .vertical
                                    )
                                    #if !os(watchOS)
                                    .textFieldStyle(.roundedBorder)
                                    #endif
                                    .lineLimit(3...5)
                                    .multilineTextAlignment(.leading)
                                    .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                                    .padding(.horizontal, 40)
                                    
                                    #if !os(watchOS)
                                    if scope == .month && [.month, .week, .day].contains(where: { textForScope($0).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                                        Menu {
                                            ForEach(IntentionPack.packs, id: \.name) { pack in
                                                Button(pack.name) {
                                                    fillEmptyDrafts(month: pack.monthly, week: pack.weekly, day: pack.daily)
                                                }
                                            }
                                            if backendHealth.isBackendAvailable {
                                                Button(String(localized: "Generate Personalized Intentions")) {
                                                    showingAIGenerator = true
                                                }
                                            }
                                        } label: {
                                            Label(String(localized: "Need Some Ideas?"), systemImage: "lightbulb")
                                        }
                                    }

                                    #endif
                                    // Quick suggestions (always visible)
                                    QuickIdeasSection(
                                        themeManager: themeManager,
                                        colorScheme: colorScheme,
                                        scope: scope,
                                        pageIndex: Binding(
                                            get: { quickIdeasPageIndex[scope] ?? 0 },
                                            set: { quickIdeasPageIndex[scope] = $0 }
                                        ),
                                        pages: Binding(
                                            get: { quickIdeasPages[scope] ?? [] },
                                            set: { quickIdeasPages[scope] = $0 }
                                        ),
                                        onSelect: { suggestion in
                                            generatedScopes.remove(scope)
                                            setTextForScope(scope, suggestion)
#if os(iOS)
                                            HapticFeedback.light()
#endif
                                        }
                                    )
                                    .padding(.horizontal, 40)
                                }
                            }
                            
                            // Completion summary (for step 4)
                            if currentStep == 4 {
                                CompletionStepContent(
                                    monthlyIntention: monthlyIntention,
                                    weeklyIntention: weeklyIntention,
                                    dailyIntention: dailyIntention,
                                    selectedPack: $selectedIntentionPack,
                                    showingAIGenerator: $showingAIGenerator,
                                    showingPackPreview: $showingPackPreview,
                                    themeManager: themeManager,
                                    colorScheme: colorScheme
                                )
                                .padding(.horizontal, 40)
                                VStack(alignment: .leading, spacing: 12) {
                                    Label("A longer view · optional", systemImage: "leaf.fill").font(.headline)
                                    TextField("This season", text: $seasonalIntention, axis: .vertical)
                                        #if !os(watchOS)
                                        .textFieldStyle(.roundedBorder)
                                        #endif
                                    #if !os(watchOS)
                                    Menu {
                                        ForEach(suggestionsForScope(.season), id: \.self) { idea in
                                            Button(idea) { seasonalIntention = idea }
                                        }
                                    } label: {
                                        Label(String(localized: "Quick ideas"), systemImage: "leaf")
                                    }
                                    #endif
                                    Text(IntentionScope.season.dateRangeLabel(for: Date()))
                                        .font(.caption).foregroundStyle(.secondary)
                                    TextField("This year", text: $yearlyIntention, axis: .vertical)
                                        #if !os(watchOS)
                                        .textFieldStyle(.roundedBorder)
                                        #endif
                                }
                                .padding(.horizontal, 40)
                            }
                            
                            Spacer(minLength: 10)
                            }
                        }
                        
                        // Gradient fade overlay at edges
                        VStack(spacing: 0) {
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    themeManager.backgroundColor(for: colorScheme).toSwiftUIColor(),
                                    themeManager.backgroundColor(for: colorScheme).toSwiftUIColor().opacity(0)
                                ]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 4)
                            .allowsHitTesting(false)
                            
                            Spacer()
                            
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    themeManager.backgroundColor(for: colorScheme).toSwiftUIColor().opacity(0),
                                    themeManager.backgroundColor(for: colorScheme).toSwiftUIColor()
                                ]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 4)
                            .allowsHitTesting(false)
                        }
                        .ignoresSafeArea()
                    }
                    
                    // Bottom buttons
                    VStack(spacing: 16) {
                        if currentStep < steps.count - 1 {
                            actionLayout {
                                // Back button (only show if not on first step)
                                if currentStep > 0 {
                                    SecondaryButton("Back", themeManager: themeManager) {
                                        handleBack()
                                    }
                                }
                                
                                // Continue button (always enabled - users can skip intentions)
                                PrimaryButton(
                                    currentStep == 0 ? LocalizedStringKey("Get Started") : LocalizedStringKey("Continue"),
                                    themeManager: themeManager
                                ) {
                                    handleContinue()
                                }
                                #if os(macOS)
                                .frame(height: 44)
                                #endif
                            }
                            .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 16 : 32)
                        } else {
                            actionLayout {
                                // Back button on final step
                                SecondaryButton("Back", themeManager: themeManager) {
                                    handleBack()
                                }
                                
                                // Dynamic button based on whether intentions were created
                                let hasIntentions = !monthlyIntention.isEmpty || !weeklyIntention.isEmpty || !dailyIntention.isEmpty || !seasonalIntention.isEmpty || !yearlyIntention.isEmpty
                                let hasPack = selectedIntentionPack != nil
                                
                                PrimaryButton(
                                    hasIntentions || hasPack ? LocalizedStringKey("Create Intentions") : LocalizedStringKey("Done"),
                                    themeManager: themeManager
                                ) {
                                    if hasIntentions || hasPack {
                                        createAllIntentions()
                                    } else {
                                        dismiss()
                                    }
                                }
                                #if os(macOS)
                                .frame(height: 44)
                                #endif
                            }
                            .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 16 : 32)
                        }
                    }
                    .padding(.vertical, isShortViewport ? 6 : 24)

                    if !isShortViewport {
                        OnboardingPageIndicator(
                            currentPage: currentStep,
                            pageCount: steps.count,
                            themeManager: themeManager
                        )
                        .padding(.bottom, 16)
                    }
                    #if os(macOS)
                    .padding(.bottom, 20)
                    #endif
                }
                #if os(macOS)
                .frame(maxWidth: 1000)
                #else
                .frame(maxWidth: .infinity)
                #endif
                
                #if os(macOS)
                // Floating close button in top left corner (macOS only)
                VStack {
                    HStack {
                        Button(action: {
                            dismiss()
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 24, weight: .regular))
                                .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor().opacity(0.6))
                                .background(
                                    Circle()
                                        .fill(themeManager.backgroundColor(for: colorScheme).toSwiftUIColor().opacity(0.8))
                                        .frame(width: 32, height: 32)
                                )
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 20)
                        .padding(.top, 20)
                        Spacer()
                    }
                    Spacer()
                }
                #endif
            }
            #if os(macOS)
            .toolbar(.hidden, for: .automatic)
            #else
            .navigationTitle(String(localized: "Getting Started"))
            .navigationBarTitleDisplayMode(.inline)
            #if os(iOS)
            .onGeometryChange(for: Bool.self) { $0.size.height < 430 } action: { isShortContent = $0 }
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") {
                        dismiss()
                    }
                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                }
            }
            #endif
            .sheet(isPresented: $showingNewIntention) {
                NewIntentionView(viewModel: viewModel)
            }
            .sheet(isPresented: $showingAIGenerator) {
                AIIntentionGeneratorView(
                    onComplete: { monthly, weekly, daily in
                        fillEmptyDrafts(month: monthly, week: weekly, day: daily, generated: true)
                        selectedIntentionPack = nil
                        showingAIGenerator = false
                    },
                    themeManager: themeManager
                )
            }
            .alert("Could Not Save Intentions", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) {
                Button("OK", role: .cancel) { saveError = nil }
            } message: {
                Text(saveError ?? "Please try again.")
            }
            .sheet(item: $showingPackPreview) { pack in
                IntentionPackPreviewView(
                    pack: pack,
                    themeManager: themeManager
                )
            }
            .task(id: currentStep) {
                if currentStep == 0 {
                    // Animate lightbulb icons with pulse animation
                    // Pulse twice (takes ~1.6 seconds at 0.8 speed), then pause, then change icon
                    // Slowed down by factor of 4: 2.4s * 4 = 9.6s
                    while !Task.isCancelled && currentStep == 0 {
                        // Wait for pulse animation to complete (2 pulses at ~0.8s each = ~1.6s)
                        // Then add a pause before changing
                        do { try await Task.sleep(nanoseconds: 9_600_000_000) } catch { return } // 9.6 seconds total (slowed by 4x)
                        if currentStep == 0 {
                            animationSpeedManager.withAnimation(0.3) {
                                lightbulbIconIndex = (lightbulbIconIndex + 1) % lightbulbIcons.count
                            }
                        }
                    }
                } else if currentStep == 1 {
                    // Animate calendar icons for monthly step
                    // Slowed down by factor of 4: 2.4s * 4 = 9.6s
                    while !Task.isCancelled && currentStep == 1 {
                        do { try await Task.sleep(nanoseconds: 9_600_000_000) } catch { return } // 9.6 seconds total (slowed by 4x)
                        if currentStep == 1 {
                            animationSpeedManager.withAnimation(0.3) {
                                calendarIconIndex = (calendarIconIndex + 1) % 2
                            }
                        }
                    }
                } else if currentStep == 2 {
                    // Animate weekly icons (7-based icons)
                    // Slowed down by factor of 4: 2.4s * 4 = 9.6s
                    while !Task.isCancelled && currentStep == 2 {
                        do { try await Task.sleep(nanoseconds: 9_600_000_000) } catch { return } // 9.6 seconds total (slowed by 4x)
                        if currentStep == 2 {
                            animationSpeedManager.withAnimation(0.3) {
                                weeklyIconIndex = (weeklyIconIndex + 1) % weeklyIcons.count
                            }
                        }
                    }
                } else if currentStep == 3 {
                    // Animate sunrise/sunset icons for daily step
                    // Slowed down by factor of 4: 2.4s * 4 = 9.6s
                    while !Task.isCancelled && currentStep == 3 {
                        do { try await Task.sleep(nanoseconds: 9_600_000_000) } catch { return } // 9.6 seconds total (slowed by 4x)
                        if currentStep == 3 {
                            animationSpeedManager.withAnimation(0.3) {
                                dailyIconIndex = (dailyIconIndex + 1) % 2
                            }
                        }
                    }
                } else {
                    lightbulbIconIndex = 0
                    calendarIconIndex = 0
                    weeklyIconIndex = 0
                    dailyIconIndex = 0
                }
            }
            .onAppear {
                // Initialize quick ideas pages
                if quickIdeasPages.isEmpty {
                    initializeQuickIdeasPages()
                }
            }
        }
    }
    
    private func handleContinue() {
        #if os(iOS)
        HapticFeedback.medium()
        #endif
        
        if currentStep < steps.count - 1 {
            animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                currentStep += 1
            }
        }
    }
    
    private func handleBack() {
        #if os(iOS)
        HapticFeedback.light()
        #endif
        
        if let pack = selectedIntentionPack {
            fillEmptyDrafts(month: pack.monthly, week: pack.weekly, day: pack.daily)
            selectedIntentionPack = nil
        }
        if currentStep > 0 {
            animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                currentStep -= 1
            }
        }
    }
    
    private func fillEmptyDrafts(month: String, week: String, day: String, generated: Bool = false) {
        let ideas: [(IntentionScope, String)] = [(.month, month), (.week, week), (.day, day)]
        for (scope, idea) in ideas where textForScope(scope).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            setTextForScope(scope, idea)
            if generated { generatedScopes.insert(scope) } else { generatedScopes.remove(scope) }
        }
    }

    private func createAllIntentions() {
        let calendar = Calendar.current
        let today = Date()
        let entries: [(String, IntentionScope)] = [
            (selectedIntentionPack?.monthly ?? monthlyIntention, .month),
            (selectedIntentionPack?.weekly ?? weeklyIntention, .week),
            (selectedIntentionPack?.daily ?? dailyIntention, .day),
            (seasonalIntention, .season),
            (yearlyIntention, .year)
        ]
        let intentions = entries.compactMap { text, scope -> Intention? in
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            return Intention(text: text, scope: scope,
                             date: scope.interval(containing: today, calendar: calendar)?.start ?? today,
                             themeId: defaultThemeId, customFont: defaultFont,
                             aiGenerated: selectedIntentionPack == nil && generatedScopes.contains(scope))
        }
        guard !intentions.isEmpty else {
            saveError = "Enter at least one intention before saving."
            return
        }
        do {
            try viewModel.addIntentions(intentions)
            #if os(iOS)
            HapticFeedback.success()
            #endif
            if let onIntentionsCreated { onIntentionsCreated() } else { dismiss() }
        } catch {
            saveError = error.localizedDescription
        }
    }

    private func bindingForScope(_ scope: IntentionScope) -> Binding<String> {
        switch scope {
        case .month: return $monthlyIntention
        case .week: return $weeklyIntention
        case .day: return $dailyIntention
        case .season: return $seasonalIntention
        case .year: return $yearlyIntention
        }
    }
    
    private func textForScope(_ scope: IntentionScope) -> String {
        switch scope {
        case .month: return monthlyIntention
        case .week: return weeklyIntention
        case .day: return dailyIntention
        case .season: return seasonalIntention
        case .year: return yearlyIntention
        }
    }
    
    private func setTextForScope(_ scope: IntentionScope, _ text: String) {
        switch scope {
        case .month: monthlyIntention = text
        case .week: weeklyIntention = text
        case .day: dailyIntention = text
        case .season: seasonalIntention = text
        case .year: yearlyIntention = text
        }
    }
    
    private func suggestionsForScope(_ scope: IntentionScope) -> [String] {
        switch scope {
        case .season:
            return ["Make room for a meaningful project", "Build a routine I can sustain", "Reconnect with the people who matter"]
        case .year:
            return ["Live with more curiosity", "Invest in lasting relationships", "Choose work that reflects my values"]
        case .month:
            return [
                String(localized: "Build healthier habits"),
                String(localized: "Focus on personal growth"),
                String(localized: "Strengthen relationships"),
                String(localized: "Show up fully in my career"),
                String(localized: "Practice mindfulness daily"),
                String(localized: "Stay open to learning"),
                String(localized: "Create work-life balance"),
                String(localized: "Be mindful with my finances"),
                String(localized: "Engage with books regularly"),
                String(localized: "Spend quality time with family"),
                String(localized: "Explore new interests"),
                String(localized: "Manage stress with care"),
                String(localized: "Nourish my body well"),
                String(localized: "Prioritize restful sleep"),
                String(localized: "Stay curious and open"),
                String(localized: "Give back to others"),
                String(localized: "Explore new places"),
                String(localized: "Create meaningful routines"),
                String(localized: "Focus on mental health"),
                String(localized: "Show up for my body"),
                String(localized: "Communicate with intention"),
                String(localized: "Create order in my space"),
                String(localized: "Practice self-care"),
                String(localized: "Be intentional with money"),
                String(localized: "Build confidence"),
                String(localized: "Explore cooking"),
                String(localized: "Spend time in nature"),
                String(localized: "Be mindful of screen time"),
                String(localized: "Practice patience"),
                String(localized: "Be more present"),
                String(localized: "Express gratitude daily"),
                String(localized: "Take breaks when needed"),
                String(localized: "Engage with language learning"),
                String(localized: "Create space for reflection"),
                String(localized: "Build better habits"),
                String(localized: "Focus on creativity"),
                String(localized: "Be mindful of my body"),
                String(localized: "Stay hydrated"),
                String(localized: "Practice deep breathing"),
                String(localized: "Set boundaries"),
                String(localized: "Be kinder to myself"),
                String(localized: "Focus on what matters"),
                String(localized: "Show up despite resistance"),
                String(localized: "Build resilience"),
                String(localized: "Practice forgiveness"),
                String(localized: "Create order intentionally"),
                String(localized: "Focus on solutions"),
                String(localized: "Celebrate small wins"),
                String(localized: "Learn from mistakes"),
                String(localized: "Be more intentional")
            ]
        case .week:
            return [
                String(localized: "Prioritize movement"),
                String(localized: "Connect with friends and loved ones"),
                String(localized: "Work with focus and purpose"),
                String(localized: "Stay open to learning"),
                String(localized: "Practice gratitude regularly"),
                String(localized: "Cook nourishing meals"),
                String(localized: "Create space for reading"),
                String(localized: "Move mindfully each day"),
                String(localized: "Reach out to family"),
                String(localized: "Practice acts of kindness"),
                String(localized: "Make meditation part of my routine"),
                String(localized: "Create space for reflection"),
                String(localized: "Try new recipes"),
                String(localized: "Spend time outdoors"),
                String(localized: "Show up fully for my work"),
                String(localized: "Engage with my hobbies"),
                String(localized: "Prioritize restful sleep"),
                String(localized: "Be mindful of social media use"),
                String(localized: "Express creativity"),
                String(localized: "Spend quality time with my partner"),
                String(localized: "Stay curious and open"),
                String(localized: "Practice deep breathing"),
                String(localized: "Create order in my space"),
                String(localized: "Plan nourishing meals"),
                String(localized: "Move my body regularly"),
                String(localized: "Read for enjoyment"),
                String(localized: "Take regular breaks"),
                String(localized: "Practice mindfulness"),
                String(localized: "Do things that bring me joy"),
                String(localized: "Focus on what matters most"),
                String(localized: "Spend time in nature"),
                String(localized: "Prioritize self-care"),
                String(localized: "Connect with the natural world"),
                String(localized: "Show kindness to others"),
                String(localized: "Practice patience"),
                String(localized: "Practice gratitude"),
                String(localized: "Be fully present in conversations"),
                String(localized: "Capture meaningful moments"),
                String(localized: "Cultivate gratitude"),
                String(localized: "Stay active"),
                String(localized: "Carve out time for myself"),
                String(localized: "Help others"),
                String(localized: "Stay open to new skills"),
                String(localized: "Manage stress mindfully"),
                String(localized: "Be compassionate with myself"),
                String(localized: "Focus on progress over perfection"),
                String(localized: "Celebrate small achievements"),
                String(localized: "Reflect and learn from experiences"),
                String(localized: "Use my time intentionally"),
                String(localized: "Find balance in my life")
            ]
        case .day:
            return [
                String(localized: "Move my body mindfully"),
                String(localized: "Connect with a family member"),
                String(localized: "Create space for reading"),
                String(localized: "Show kindness to someone"),
                String(localized: "Take time to meditate"),
                String(localized: "Reflect on what I'm grateful for"),
                String(localized: "Stay hydrated"),
                String(localized: "Nourish my body well"),
                String(localized: "Return to my breath when stressed"),
                String(localized: "Spend time outside"),
                String(localized: "Show up despite resistance"),
                String(localized: "Engage with a hobby"),
                String(localized: "Connect with a friend"),
                String(localized: "Express creativity"),
                String(localized: "Prioritize movement"),
                String(localized: "Create conditions for restful sleep"),
                String(localized: "Be mindful of phone use"),
                String(localized: "Cook a nourishing meal"),
                String(localized: "Stay open to learning"),
                String(localized: "Practice mindfulness"),
                String(localized: "Help someone"),
                String(localized: "Spend time in nature"),
                String(localized: "Practice self-care"),
                String(localized: "Be present in the moment"),
                String(localized: "Express gratitude"),
                String(localized: "Take breaks when needed"),
                String(localized: "Do something fun"),
                String(localized: "Practice patience"),
                String(localized: "Be kind to myself"),
                String(localized: "Focus on what matters most"),
                String(localized: "Work with intention"),
                String(localized: "Practice deep breathing"),
                String(localized: "Move my body"),
                String(localized: "Spend quality time with someone"),
                String(localized: "Engage with learning"),
                String(localized: "Manage stress with care"),
                String(localized: "Be intentional"),
                String(localized: "Celebrate a small win"),
                String(localized: "Learn from today"),
                String(localized: "Practice balance"),
                String(localized: "Do something I enjoy"),
                String(localized: "Be present"),
                String(localized: "Practice gratitude"),
                String(localized: "Take care of myself"),
                String(localized: "Focus on progress"),
                String(localized: "Be patient"),
                String(localized: "Practice kindness"),
                String(localized: "Be mindful"),
                String(localized: "Do my best"),
                String(localized: "Be present today")
            ]
        }
    }
    
    private func initializeQuickIdeasPages() {
        let allSuggestions = [
            IntentionScope.month: suggestionsForScope(.month),
            IntentionScope.week: suggestionsForScope(.week),
            IntentionScope.day: suggestionsForScope(.day)
        ]
        
        // Create 10 pages of 5 suggestions each for each scope
        var pagesDict: [IntentionScope: [[String]]] = [:]
        
        for scope in [IntentionScope.month, .week, .day] {
            let suggestions = allSuggestions[scope] ?? []
            var scopePages: [[String]] = []
            
            for i in 0..<10 {
                let startIndex = i * 5
                let endIndex = min(startIndex + 5, suggestions.count)
                if startIndex < suggestions.count {
                    scopePages.append(Array(suggestions[startIndex..<endIndex]))
                } else {
                    // Wrap around if we run out
                    let wrapped = Array(suggestions.prefix(5))
                    scopePages.append(wrapped)
                }
            }
            
            // Shuffle pages for randomization
            scopePages.shuffle()
            pagesDict[scope] = scopePages
            // Randomize starting page for this scope
            quickIdeasPageIndex[scope] = Int.random(in: 0..<10)
        }
        
        quickIdeasPages = pagesDict
    }
}

struct GuideStep {
    let title: String
    let description: String
    let icon: String
    var scope: IntentionScope? = nil
    var placeholder: String? = nil
    var showExamples: Bool = false
    var isComplete: Bool = false
}

struct AnimatedWeeklyIcon: View {
    let iconIndex: Int
    let icon: String
    @ObservedObject var themeManager: AppThemeManager
    let colorScheme: ColorScheme
    @StateObject private var animationSpeedManager = AnimationSpeedManager.shared
    @State private var isPulsing = false
    
    private var primaryColor: Color {
        themeManager.accentColor(for: colorScheme).toSwiftUIColor()
    }
    
    private var secondaryColor: Color {
        let accent = themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        return accent.opacity(0.7)
    }
    
    private var tertiaryColor: Color {
        let accent = themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        return accent.opacity(0.5)
    }
    
    var body: some View {
        Image(systemName: icon)
            .symbolRenderingMode(.palette)
            .foregroundStyle(
                primaryColor,
                secondaryColor,
                tertiaryColor
            )
            .font(.system(size: 64, weight: .ultraLight))
            .symbolEffect(.pulse, options: .repeat(2).speed(animationSpeedManager.symbolEffectSpeed(for: 0.8)), value: isPulsing)
            .frame(width: 64, height: 64) // Fixed size to prevent content shift
            .id(iconIndex) // Force view update on icon change
            .onAppear {
                // Start pulsing when view appears
                isPulsing = true
            }
            .onChange(of: iconIndex) { oldValue, newValue in
                // Reset and restart pulse animation when icon changes
                isPulsing = false
                // Small delay to ensure smooth transition
                Task {
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
                    await MainActor.run {
                        isPulsing = true
                    }
                }
            }
    }
}

struct AnimatedDailyIcon: View {
    let iconIndex: Int
    @ObservedObject var themeManager: AppThemeManager
    let colorScheme: ColorScheme
    @StateObject private var animationSpeedManager = AnimationSpeedManager.shared
    @State private var isPulsing = false
    
    private var iconName: String {
        iconIndex == 0 ? "sunrise.fill" : "sunset.fill"
    }
    
    private var primaryColor: Color {
        themeManager.accentColor(for: colorScheme).toSwiftUIColor()
    }
    
    private var secondaryColor: Color {
        let accent = themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        return accent.opacity(0.7)
    }
    
    private var tertiaryColor: Color {
        let accent = themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        return accent.opacity(0.5)
    }
    
    var body: some View {
        Image(systemName: iconName)
            .symbolRenderingMode(.palette)
            .foregroundStyle(
                primaryColor,
                secondaryColor,
                tertiaryColor
            )
            .font(.system(size: 64, weight: .ultraLight))
            .symbolEffect(.pulse, options: .repeat(2).speed(animationSpeedManager.symbolEffectSpeed(for: 0.8)), value: isPulsing)
            .frame(width: 64, height: 64) // Fixed size to prevent content shift
            .id(iconIndex) // Force view update on icon change
            .onAppear {
                // Start pulsing when view appears
                isPulsing = true
            }
            .onChange(of: iconIndex) { oldValue, newValue in
                // Reset and restart pulse animation when icon changes
                isPulsing = false
                // Small delay to ensure smooth transition
                Task {
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
                    await MainActor.run {
                        isPulsing = true
                    }
                }
            }
    }
}

struct AnimatedCalendarIcon: View {
    let iconIndex: Int
    @ObservedObject var themeManager: AppThemeManager
    let colorScheme: ColorScheme
    @StateObject private var animationSpeedManager = AnimationSpeedManager.shared
    @State private var isPulsing = false
    
    private var currentDay: Int {
        Calendar.current.component(.day, from: Date())
    }
    
    private var iconName: String {
        iconIndex == 0 ? "calendar" : "\(currentDay).calendar"
    }
    
    private var primaryColor: Color {
        themeManager.accentColor(for: colorScheme).toSwiftUIColor()
    }
    
    private var secondaryColor: Color {
        let accent = themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        return accent.opacity(0.7)
    }
    
    private var tertiaryColor: Color {
        let accent = themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        return accent.opacity(0.5)
    }
    
    var body: some View {
        Image(systemName: iconName)
            .symbolRenderingMode(.palette)
            .foregroundStyle(
                primaryColor,
                secondaryColor,
                tertiaryColor
            )
            .font(.system(size: 64, weight: .ultraLight))
            .symbolEffect(.pulse, options: .repeat(2).speed(animationSpeedManager.symbolEffectSpeed(for: 0.8)), value: isPulsing)
            .frame(width: 64, height: 64) // Fixed size to prevent content shift
            .id(iconIndex) // Force view update on icon change
            .onAppear {
                // Start pulsing when view appears
                isPulsing = true
            }
            .onChange(of: iconIndex) { oldValue, newValue in
                // Reset and restart pulse animation when icon changes
                isPulsing = false
                // Small delay to ensure smooth transition
                Task {
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
                    await MainActor.run {
                        isPulsing = true
                    }
                }
            }
    }
}

struct AnimatedLightbulbIcon: View {
    let iconIndex: Int
    let icon: String
    @ObservedObject var themeManager: AppThemeManager
    let colorScheme: ColorScheme
    @StateObject private var animationSpeedManager = AnimationSpeedManager.shared
    @State private var isPulsing = false
    
    private var primaryColor: Color {
        themeManager.accentColor(for: colorScheme).toSwiftUIColor()
    }
    
    private var secondaryColor: Color {
        // Use a complementary color from the theme
        let accent = themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        // Create a slightly lighter/different shade for variety
        return accent.opacity(0.7)
    }
    
    private var tertiaryColor: Color {
        // Use another complementary color
        let accent = themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        return accent.opacity(0.5)
    }
    
    var body: some View {
        Image(systemName: icon)
            .symbolRenderingMode(.palette)
            .foregroundStyle(
                primaryColor,
                secondaryColor,
                tertiaryColor
            )
            .font(.system(size: 64, weight: .ultraLight))
            .symbolEffect(.pulse, options: .repeat(2).speed(animationSpeedManager.symbolEffectSpeed(for: 0.8)), value: isPulsing)
            .frame(width: 64, height: 64) // Fixed size to prevent content shift
            .id(iconIndex) // Force view update on icon change
            .onAppear {
                // Start pulsing when view appears
                isPulsing = true
            }
            .onChange(of: iconIndex) { oldValue, newValue in
                // Reset and restart pulse animation when icon changes
                isPulsing = false
                // Small delay to ensure smooth transition
                Task {
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
                    await MainActor.run {
                        isPulsing = true
                    }
                }
            }
    }
}

struct QuickIdeasSection: View {
    @ObservedObject private var animationSpeedManager = AnimationSpeedManager.shared
    @ObservedObject var themeManager: AppThemeManager
    let colorScheme: ColorScheme
    let scope: IntentionScope
    @Binding var pageIndex: Int
    @Binding var pages: [[String]]
    let onSelect: (String) -> Void
    
    @State private var dragOffset: CGFloat = 0
    @State private var isDragging = false
    
    private var currentPage: [String] {
        guard pageIndex >= 0 && pageIndex < pages.count else {
            return []
        }
        return pages[pageIndex]
    }
    
    var body: some View {
        VStack(spacing: 12) {
            #if os(macOS)
            // Centered layout for macOS
            HStack {
                Button(action: {
                    animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                        navigateToPrevious()
                    }
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Text(String(localized: "Quick ideas"))
                    .font(.system(size: 13, weight: .medium, design: .default))
                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                
                Spacer()
                
                Button(action: {
                    animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                        navigateToNext()
                    }
                }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            #else
            // Original layout for iOS
            HStack {
                Button(action: {
                    animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                        navigateToPrevious()
                    }
                    HapticFeedback.light()
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                
                Text(String(localized: "Quick ideas:"))
                    .font(.system(size: 13, weight: .medium, design: .default))
                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                
                Spacer()
                
                Button(action: {
                    animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                        navigateToNext()
                    }
                    HapticFeedback.light()
                }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
            }
            #endif
            
            // Content with swipe gesture and animation
            VStack(spacing: 12) {
                ForEach(currentPage, id: \.self) { suggestion in
                    Button(action: {
                        onSelect(suggestion)
                        #if os(iOS)
                        HapticFeedback.light()
                        #endif
                    }) {
                        Text(suggestion)
                            .font(.system(size: 13, weight: .regular, design: .default))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                    .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                }
            }
            .offset(x: dragOffset)
            .id(pageIndex) // Force view update on page change for animation
            .gesture(
                DragGesture()
                    .onChanged { value in
                        isDragging = true
                        dragOffset = value.translation.width
                    }
                    .onEnded { value in
                        isDragging = false
                        let threshold: CGFloat = 50
                        
                        if abs(value.translation.width) > threshold {
                            if value.translation.width > 0 {
                                // Swipe right - go to previous
                                animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                                    navigateToPrevious()
                                }
                                #if os(iOS)
                                HapticFeedback.light()
                                #endif
                            } else {
                                // Swipe left - go to next
                                animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                                    navigateToNext()
                                }
                                #if os(iOS)
                                HapticFeedback.light()
                                #endif
                            }
                        }
                        
                        animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                            dragOffset = 0
                        }
                    }
            )
        }
    }
    
    private func navigateToNext() {
        let nextIndex = pageIndex + 1
        
        if nextIndex >= pages.count {
            // Wrap around to beginning
            pageIndex = 0
        } else {
            pageIndex = nextIndex
        }
    }
    
    private func navigateToPrevious() {
        let prevIndex = pageIndex - 1
        
        if prevIndex < 0 {
            // Wrap around to end
            pageIndex = pages.count - 1
        } else {
            pageIndex = prevIndex
        }
    }
}

struct InteractiveExampleCard: View {
    @ObservedObject private var animationSpeedManager = AnimationSpeedManager.shared
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var themeManager: AppThemeManager
    let title: String
    let examples: [String]
    @Binding var currentIndex: Int
    @Binding var lastTapTime: Date?
    let isGood: Bool
    
    @State private var dragOffset: CGFloat = 0
    @State private var isDragging = false
    @State private var tapTask: Task<Void, Never>?
    
    private var currentExample: String {
        examples[currentIndex]
    }
    
    private var iconName: String {
        isGood ? "checkmark.circle" : "xmark.circle"
    }
    
    private var titleFont: Font {
        isGood
            ? .system(size: 13, weight: .semibold, design: .rounded)
            : .system(size: 13, weight: .medium, design: .default)
    }
    
    private var textFont: Font {
        isGood
            ? .system(size: 14, weight: .regular, design: .rounded)
            : .system(size: 14, weight: .light, design: .default)
    }
    
    private var iconColor: Color {
        isGood
            ? themeManager.accentColor(for: colorScheme).toSwiftUIColor()
            : themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor().opacity(0.6)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: iconName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(iconColor)
                Text(title)
                    .font(titleFont)
                    .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
            }
            
            Text(currentExample)
                .font(textFont)
                .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    colorScheme == .dark
                        ? themeManager.currentTheme.darkSecondaryButtonBackground.toSwiftUIColor().opacity(0.4)
                        : Color.white.opacity(0.6)
                )
        )
        .offset(x: dragOffset)
        .simultaneousGesture(
            DragGesture()
                .onChanged { value in
                    isDragging = true
                    dragOffset = value.translation.width
                }
                .onEnded { value in
                    isDragging = false
                    let threshold: CGFloat = 50
                    
                    if abs(value.translation.width) > threshold {
                        if value.translation.width > 0 {
                            // Swipe right - go to previous
                            navigateToPrevious()
                        } else {
                            // Swipe left - go to next
                            navigateToNext()
                        }
                    }
                    
                    animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                        dragOffset = 0
                    }
                }
        )
        .onTapGesture(count: 2) {
            // Double tap - go to previous
            tapTask?.cancel()
            navigateToPrevious()
            #if os(iOS)
            HapticFeedback.light()
            #endif
        }
        .onTapGesture(count: 1) {
            // Single tap - go to next (with delay to detect double tap)
            tapTask?.cancel()
            tapTask = Task {
                try? await Task.sleep(nanoseconds: 200_000_000) // 200ms delay
                if !Task.isCancelled {
                    await MainActor.run {
                        navigateToNext()
                        #if os(iOS)
                        HapticFeedback.light()
                        #endif
                    }
                }
            }
        }
    }
    
    private func navigateToNext() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            currentIndex = (currentIndex + 1) % examples.count
        }
    }
    
    private func navigateToPrevious() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            if currentIndex == 0 {
                currentIndex = examples.count - 1
            } else {
                currentIndex -= 1
            }
        }
    }
}

struct IntentionPack: Identifiable {
    let id = UUID()
    let name: String
    let description: String
    let monthly: String
    let weekly: String
    let daily: String

    init(name: LocalizedStringResource, description: LocalizedStringResource,
         monthly: LocalizedStringResource, weekly: LocalizedStringResource, daily: LocalizedStringResource) {
        self.name = String(localized: name)
        self.description = String(localized: description)
        self.monthly = String(localized: monthly)
        self.weekly = String(localized: weekly)
        self.daily = String(localized: daily)
    }
}

extension IntentionPack {
    static let packs: [IntentionPack] = [
        IntentionPack(
            name: "Wellness & Balance",
            description: "Focus on health, mindfulness, and self-care",
            monthly: "Prioritize my physical and mental well-being",
            weekly: "Make time for rest and recovery",
            daily: "Take care of my body and mind"
        ),
        IntentionPack(
            name: "Growth & Learning",
            description: "Develop new skills and expand knowledge",
            monthly: "Focus on personal and professional growth",
            weekly: "Dedicate time to learning",
            daily: "Learn something new or practice a skill"
        ),
        IntentionPack(
            name: "Connection & Relationships",
            description: "Strengthen bonds with others",
            monthly: "Nurture meaningful relationships",
            weekly: "Connect with friends and family",
            daily: "Show appreciation to someone I care about"
        ),
        IntentionPack(
            name: "Productivity & Focus",
            description: "Work with purpose and stay organized",
            monthly: "Show up fully for my work",
            weekly: "Focus on important work",
            daily: "Focus on what matters most"
        )
    ]
}

struct CompletionStepContent: View {
    let monthlyIntention: String
    let weeklyIntention: String
    let dailyIntention: String
    @Binding var selectedPack: IntentionPack?
    @Binding var showingAIGenerator: Bool
    @Binding var showingPackPreview: IntentionPack?
    @ObservedObject var themeManager: AppThemeManager
    let colorScheme: ColorScheme
    
    private var hasIntentions: Bool {
        !monthlyIntention.isEmpty || !weeklyIntention.isEmpty || !dailyIntention.isEmpty
    }
    
    var body: some View {
        VStack(spacing: 24) {
            if hasIntentions {
                // Show created intentions
                VStack(spacing: 20) {
                    Text(String(localized: "You're All Set!"))
                        .font(.system(size: 28, weight: .light, design: .default))
                        .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                    
                    Text(String(localized: "You've created your first intentions! They'll appear on your home screen and help keep you focused. You can always add more or edit existing ones."))
                        .font(.system(size: 16, weight: .regular, design: .default))
                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                    
                    VStack(spacing: 16) {
                        if !monthlyIntention.isEmpty {
                            IntentionSummaryCard(
                                scope: .month,
                                text: monthlyIntention,
                                themeManager: themeManager
                            )
                        }
                        
                        if !weeklyIntention.isEmpty {
                            IntentionSummaryCard(
                                scope: .week,
                                text: weeklyIntention,
                                themeManager: themeManager
                            )
                        }
                        
                        if !dailyIntention.isEmpty {
                            IntentionSummaryCard(
                                scope: .day,
                                text: dailyIntention,
                                themeManager: themeManager
                            )
                        }
                    }
                }
            } else {
                // Show options for creating intentions
                VStack(spacing: 24) {
                    Image(systemName: "target")
                        .font(.system(size: 64, weight: .ultraLight))
                        .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        .symbolEffect(.variableColor.iterative, options: .repeating.speed(0.5))
                        .symbolEffect(.pulse, options: .repeating.speed(0.5))
                    
                    Text(String(localized: "Need Some Ideas?"))
                        .font(.system(size: 28, weight: .light, design: .default))
                        .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                    
                    Text(String(localized: "If you're not sure where to start, here are some ready-to-use intention packs. You can preview them to see what they include."))
                        .font(.system(size: 16, weight: .regular, design: .default))
                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                    
                    // Intention packs
                    VStack(spacing: 12) {
                        ForEach(IntentionPack.packs, id: \.name) { pack in
                            IntentionPackCard(
                                pack: pack,
                                isSelected: selectedPack?.name == pack.name,
                                themeManager: themeManager,
                                colorScheme: colorScheme,
                                onSelect: {
                                    selectedPack = pack
                                    #if os(iOS)
                                    HapticFeedback.light()
                                    #endif
                                },
                                onPreview: {
                                    showingPackPreview = pack
                                    #if os(iOS)
                                    HapticFeedback.light()
                                    #endif
                                }
                            )
                        }
                    }
                    
                    // AI option - only show if backend is available
                    if BackendHealthManager.shared.isBackendAvailable {
                        Button(action: {
                            showingAIGenerator = true
                            #if os(iOS)
                            HapticFeedback.medium()
                            #endif
                        }) {
                            HStack {
                                Image(systemName: "target")
                                    .font(.system(size: 16, weight: .medium))
                                    .symbolEffect(.variableColor.iterative, options: .repeating.speed(0.5))
                                    .symbolEffect(.pulse, options: .repeating.speed(0.5))
                                Text(String(localized: "Or tell us about yourself and we'll create custom intentions"))
                                    .font(.system(size: 15, weight: .medium, design: .default))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                        .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                    }
                }
            }
        }
    }
}

struct IntentionPackCard: View {
    let pack: IntentionPack
    let isSelected: Bool
    @ObservedObject var themeManager: AppThemeManager
    let colorScheme: ColorScheme
    let onSelect: () -> Void
    let onPreview: () -> Void
    
    var body: some View {
        HStack(spacing: 0) {
            Button(action: onSelect) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(pack.name)
                            .font(.system(size: 16, weight: .semibold, design: .default))
                            .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                        
                        Spacer()
                        
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 20, weight: .medium))
                                .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        }
                    }
                    
                    Text(pack.description)
                        .font(.system(size: 14, weight: .regular, design: .default))
                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            
            // Preview button
            Button(action: onPreview) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    isSelected
                        ? themeManager.accentColor(for: colorScheme).toSwiftUIColor().opacity(0.1)
                        : (colorScheme == .dark
                            ? themeManager.currentTheme.darkSecondaryButtonBackground.toSwiftUIColor().opacity(0.4)
                            : Color.white.opacity(0.6))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    isSelected
                        ? themeManager.accentColor(for: colorScheme).toSwiftUIColor()
                        : themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor().opacity(0.1),
                    lineWidth: isSelected ? 2 : 1
                )
        )
    }
}

struct IntentionSummaryCard: View {
    @Environment(\.colorScheme) var colorScheme
    let scope: IntentionScope
    let text: String
    @ObservedObject var themeManager: AppThemeManager
    
    private var scopeIcon: String {
        switch scope {
        case .month: return "calendar"
        case .week: return "calendar.badge.clock"
        case .day: return "sun.max.fill"
        case .season: return "leaf.fill"
        case .year: return "calendar.circle"
        }
    }
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: scopeIcon)
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                .frame(width: 32)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(scope.displayName)
                    .font(.system(size: 12, weight: .semibold, design: .default))
                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                
                Text(text)
                    .font(.system(size: 15, weight: .regular, design: .default))
                    .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
            }
            
            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    colorScheme == .dark
                        ? themeManager.currentTheme.darkSecondaryButtonBackground.toSwiftUIColor().opacity(0.4)
                        : Color.white.opacity(0.6)
                )
        )
    }
}

struct AIIntentionGeneratorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) var colorScheme
    
    let onComplete: (String, String, String) -> Void
    
    @State private var userInfo: String = ""
    @State private var isGenerating = false
    @State private var showingConsent = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var generationTask: Task<Void, Never>?
    @ObservedObject var themeManager: AppThemeManager
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground(themeManager: themeManager)
                
                FadedScrollView(themeManager: themeManager) {
                    VStack(spacing: 24) {
                        Image(systemName: "target")
                            .font(.system(size: 48, weight: .ultraLight))
                            .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                            .symbolEffect(.variableColor.iterative, options: .repeating.speed(0.5))
                            .symbolEffect(.pulse, options: .repeating.speed(0.5))
                        
                        Text(String(localized: "Generate Personalized Intentions"))
                            .font(.system(size: 24, weight: .light, design: .default))
                            .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                        
                        Text(String(localized: "Tell us a bit about yourself, your goals, or what you'd like to focus on, and we'll create personalized intentions for you."))
                            .font(.system(size: 16, weight: .regular, design: .default))
                            .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                            .multilineTextAlignment(.center)
                            .lineSpacing(4)
                        
                        Group {
                            #if os(watchOS)
                            TextField("Your goals", text: $userInfo)
                            #else
                            TextEditor(text: $userInfo)
                                .frame(minHeight: 120)
                            #endif
                        }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(
                                        colorScheme == .dark
                                            ? themeManager.currentTheme.darkSecondaryButtonBackground.toSwiftUIColor().opacity(0.4)
                                            : Color.white.opacity(0.6)
                                    )
                            )
                            #if !os(watchOS)
                            .overlay(
                                Group {
                                    if userInfo.isEmpty {
                                        Text(String(localized: "e.g., I want to focus on health, build better relationships, and advance in my career..."))
                                            .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                                            .padding(.top, 16)
                                            .padding(.leading, 12)
                                            .allowsHitTesting(false)
                                    }
                                },
                                alignment: .topLeading
                            )
                            #endif
                        
                        if isGenerating {
                            ProgressView()
                                .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        } else {
                            PrimaryButton(LocalizedStringKey("Generate Intentions"), themeManager: themeManager) {
                                generateIntentions()
                            }
                            .disabled(userInfo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                    .padding(40)
                }
            }
            .sheet(isPresented: $showingConsent) {
                LegalConsentView(onAccept: {
                    do {
                        try ConsentManager.shared.acceptTerms(modelContext: modelContext)
                        generateIntentions()
                    } catch {
                        errorMessage = error.localizedDescription
                        showingError = true
                    }
                }, onDecline: {})
            }
            .alert("Could Not Generate Intentions", isPresented: $showingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage)
            }
            .onDisappear { generationTask?.cancel() }
            .navigationTitle(String(localized: "AI Generator"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") {
                        dismiss()
                    }
                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                }
            }
        }
    }
    
    private func generateIntentions() {
        guard !isGenerating else { return }
        guard ConsentManager.shared.hasAcceptedTerms(modelContext: modelContext) else {
            showingConsent = true
            return
        }
        isGenerating = true
        generationTask = Task { @MainActor in
            defer { isGenerating = false }
            do {
                let response = try await APIClient.shared.generateWeeklyIntentions(
                    userInfo: userInfo.trimmingCharacters(in: .whitespacesAndNewlines),
                    weekStartDate: Date(),
                    modelContext: modelContext
                )
                try Task.checkCancellation()
                try ConsentManager.shared.requireConsent(modelContext: modelContext)
                guard let month = response.intentions.first(where: { $0.scope == "month" }),
                      let week = response.intentions.first(where: { $0.scope == "week" }),
                      let day = response.intentions.first(where: { $0.scope == "day" }),
                      [month.text, week.text, day.text].allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
                    throw APIClient.APIError.invalidResponse
                }
                onComplete(month.text, week.text, day.text)
                dismiss()
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = error.localizedDescription
                showingError = true
            }
        }
    }
}

struct IntentionPackPreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) var colorScheme
    let pack: IntentionPack
    @ObservedObject var themeManager: AppThemeManager
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground(themeManager: themeManager)
                
                FadedScrollView(themeManager: themeManager) {
                    VStack(spacing: 24) {
                        Text(String(localized: "Preview"))
                            .font(.system(size: 20, weight: .light, design: .default))
                            .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                        
                        Text(pack.name)
                            .font(.system(size: 24, weight: .light, design: .default))
                            .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                        
                        Text(pack.description)
                            .font(.system(size: 16, weight: .regular, design: .default))
                            .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                            .multilineTextAlignment(.center)
                        
                        VStack(spacing: 16) {
                            IntentionSummaryCard(
                                scope: .month,
                                text: pack.monthly,
                                themeManager: themeManager
                            )
                            
                            IntentionSummaryCard(
                                scope: .week,
                                text: pack.weekly,
                                themeManager: themeManager
                            )
                            
                            IntentionSummaryCard(
                                scope: .day,
                                text: pack.daily,
                                themeManager: themeManager
                            )
                        }
                    }
                    .padding(40)
                }
            }
            .navigationTitle(String(localized: "Pack Preview"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") {
                        dismiss()
                    }
                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                }
            }
        }
    }
}

#Preview {
    let container = try! ModelContainer(for: Intention.self, IntentionTheme.self, UserPreferences.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    IntentionGuideView(modelContext: container.mainContext)
        .modelContainer(container)
        .environmentObject(AppThemeManager())
}

