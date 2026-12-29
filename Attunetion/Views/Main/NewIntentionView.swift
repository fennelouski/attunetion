//
//  NewIntentionView.swift
//  Attunetion
//
//  Created by Nathan Fennel on 12/2/25.
//

import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#endif

struct NewIntentionView: View {
    var viewModel: IntentionsViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) var colorScheme
    @EnvironmentObject var themeManager: AppThemeManager
    
    @State private var intentionText: String = ""
    @State private var selectedScope: IntentionScope = .day
    @State private var selectedDate: Date = Date()
    @State private var selectedTheme: IntentionTheme? = nil
    @State private var selectedFont: String? = nil
    @State private var hasLoadedAppearanceDefaults = false
    @State private var showingThemePicker = false
    @State private var showingFontPicker = false
    @State private var showingValidationAlert = false
    @State private var validationMessage = ""
    @State private var isGeneratingAITheme = false
    @State private var showingAIConsent = false
    @State private var showingGuide = false
    #if os(macOS)
    var initialSuggestion: PersonalizedIntentionSuggestion?
    @State private var showingSuggestions = false
    @State private var usedSuggestion = false
    #endif
    #if os(iOS)
    @FocusState private var isTextEditorFocused: Bool
    #endif
    
    private var characterCount: Int {
        intentionText.count
    }
    
    private var defaultDateForScope: Date {
        selectedScope.interval(containing: Date())?.start ?? Date()
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground(themeManager: themeManager)
                
                Form {
                Section {
                    // Text editor
                    #if os(watchOS)
                    TextField("Enter your intention", text: $intentionText, axis: .vertical)
                        .lineLimit(5...10)
                    #else
                    TextEditor(text: $intentionText)
                        .accessibilityIdentifier("intention-draft")
                        #if os(macOS)
                        .frame(height: 126)
                        #else
                        .frame(minHeight: 120)
                        #endif
                        #if os(iOS)
                        .focused($isTextEditorFocused)
                        #endif
                        .overlay(
                            Group {
                                if intentionText.isEmpty {
                                    Text(String(localized: "Enter your intention..."))
                                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                                        .padding(.top, 8)
                                        .padding(.leading, 5)
                                        .allowsHitTesting(false)
                                }
                            },
                            alignment: .topLeading
                        )
                    #endif
                    
                    // Character count and guide button
                    HStack {
                        if intentionText.isEmpty {
                            Button(action: {
                                #if os(iOS)
                                HapticFeedback.light()
                                isTextEditorFocused = false
                                #endif
                                showingGuide = true
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "lightbulb.fill")
                                        .font(.system(size: 14, weight: .medium))
                                    Text(String(localized: "Need inspiration?"))
                                        .font(.system(size: 14, weight: .medium, design: .default))
                                }
                                .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                            }
                        }
                        #if os(macOS)
                        Button("Suggestions", systemImage: "sparkles") {
                            showingSuggestions = true
                        }
                        .help(Text("Generate Personalized Intentions"))
                        .accessibilityIdentifier("composer-suggestions")
                        #endif
                        Spacer()
                        Text("\(characterCount)/100")
                            .font(.system(size: 12, weight: .regular, design: .default))
                            .foregroundColor(characterCount > 100 ? .red : themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                    }
                } header: {
                    ThemedSectionHeader(
                        text: String(localized: "Intention"),
                        themeManager: themeManager
                    )
                }
                
                Section {
                    // Scope selector
                    Picker(String(localized: "Scope"), selection: $selectedScope) {
                        ForEach(IntentionScope.allCases, id: \.self) { scope in
                            Text(scope.displayName).tag(scope)
                        }
                    }
                    .onChange(of: selectedScope) { _, _ in
                        selectedDate = defaultDateForScope
                        #if os(iOS)
                        isTextEditorFocused = false
                        #endif
                    }
                    
                    if selectedScope == .season || selectedScope == .year {
                        Text(selectedScope.dateRangeLabel(for: selectedDate))
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // Date picker
                    DatePicker(
                        String(localized: "Date"),
                        selection: $selectedDate,
                        displayedComponents: selectedScope == .day ? [.date] : [.date]
                    )
                    #if os(iOS)
                    .onChange(of: selectedDate) { _, _ in
                        isTextEditorFocused = false
                    }
                    #endif
                } header: {
                    Text(String(localized: "Timing"))
                }
                
                Section {
                    // Theme picker toggle
                    Button(action: {
                        #if os(iOS)
                        HapticFeedback.light()
                        isTextEditorFocused = false
                        #endif
                        showingThemePicker.toggle()
                    }) {
                        HStack {
                            Text(String(localized: "Theme"))
                                .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                            Spacer()
                            if let theme = selectedTheme {
                                Text(theme.name)
                                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                            } else {
                                Text(String(localized: "None"))
                                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                        }
                    }
                    
                    if showingThemePicker {
                        ThemePickerView(
                            selectedTheme: Binding(
                                get: { selectedTheme },
                                set: { newTheme in
                                    selectedTheme = newTheme
                                    #if os(iOS)
                                    isTextEditorFocused = false
                                    #endif
                                }
                            ),
                            intentionText: intentionText,
                            modelContext: modelContext,
                            themeManager: themeManager,
                            onAIGenerate: { await generateAITheme() },
                            maxUnsplashThemes: 5,
                            currentUnsplashThemeCount: viewModel.unsplashThemeUsageCount()
                        )
                        .padding(.vertical, 8)
                    }
                    
                    // Font picker toggle
                    Button(action: {
                        #if os(iOS)
                        HapticFeedback.light()
                        isTextEditorFocused = false
                        #endif
                        showingFontPicker.toggle()
                    }) {
                        HStack {
                            Text(String(localized: "Font"))
                                .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                            Spacer()
                            if let fontId = selectedFont,
                               let fontOption = FontOption.all.first(where: { $0.id == fontId }) {
                                Text(fontOption.name)
                                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                            } else {
                                Text(String(localized: "System Default"))
                                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                        }
                    }
                    
                    if showingFontPicker {
                        FontPickerView(
                            selectedFont: Binding(
                                get: { selectedFont },
                                set: { newFont in
                                    selectedFont = newFont
                                    #if os(iOS)
                                    isTextEditorFocused = false
                                    #endif
                                }
                            ),
                            themeManager: themeManager
                        )
                        .padding(.vertical, 8)
                    }
                } header: {
                    ThemedSectionHeader(text: String(localized: "Customization"), themeManager: themeManager)
                }
                
                // Preview section
                if !intentionText.isEmpty {
                    Section {
                        IntentionPreviewCard(
                            text: intentionText,
                            scope: selectedScope,
                            date: selectedDate,
                            theme: selectedTheme,
                            font: selectedFont,
                            themeManager: themeManager
                        )
                    } header: {
                        ThemedSectionHeader(text: String(localized: "Preview"), themeManager: themeManager)
                    }
                }
            }
            #if os(macOS)
            .formStyle(.grouped)
            #endif
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(String(localized: "New Intention"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    #if os(iOS)
                    Button {
                        dismiss()
                    } label: {
                        Label("Cancel", systemImage: "xmark")
                    }
                    .labelStyle(.iconOnly)
                    #else
                    Button("Cancel") {
                        dismiss()
                    }
                    #endif
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        saveIntention()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                    .foregroundColor(themeManager.buttonTextColor(for: colorScheme).toSwiftUIColor())
                    .disabled(intentionText.trimmingCharacters(in: .whitespacesAndNewlines).count < 3)
                }
            }
            .sheet(isPresented: $showingAIConsent) {
                LegalConsentView(onAccept: {
                    do {
                        try ConsentManager.shared.acceptTerms(modelContext: modelContext)
                        Task { await generateAITheme() }
                    } catch {
                        validationMessage = error.localizedDescription
                        showingValidationAlert = true
                    }
                }, onDecline: {})
            }
            .alert("Validation Error", isPresented: $showingValidationAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(validationMessage)
            }
            .sheet(isPresented: $showingGuide) {
                IntentionGuideView(modelContext: modelContext) {
                    // When intentions are created through the guide, dismiss both the guide and this view
                    // This takes the user back to the intentions list showing their newly created intentions
                    showingGuide = false
                    dismiss()
                }
            }
            #if os(macOS)
            .sheet(isPresented: $showingSuggestions) {
                AIIntentionGeneratorView(themeManager: themeManager, onSelect: { suggestion in
                    applySuggestion(suggestion)
                    showingSuggestions = false
                })
            }
            #endif
            .onAppear {
                guard !hasLoadedAppearanceDefaults else { return }
                #if os(macOS)
                if let initialSuggestion { applySuggestion(initialSuggestion) }
                #endif
                selectedDate = defaultDateForScope
                loadAppearanceDefaults()
                #if os(iOS)
                // Focus the text editor when view appears and text is empty
                if intentionText.isEmpty {
                    // Use a small delay to ensure the view is fully rendered
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        isTextEditorFocused = true
                    }
                }
                #endif
            }
        }
        #if os(macOS)
        .frame(minWidth: 360, idealWidth: 540, minHeight: 320, idealHeight: 550)
        #endif
    }

    #if os(macOS)
    private func applySuggestion(_ suggestion: PersonalizedIntentionSuggestion) {
        intentionText = suggestion.text
        selectedScope = suggestion.scope
        usedSuggestion = true
    }
    #endif
    
    private func loadAppearanceDefaults() {
        guard !hasLoadedAppearanceDefaults else { return }
        hasLoadedAppearanceDefaults = true
        guard let preferences = UserPreferencesRepository(modelContext: modelContext).getPreferences() else { return }
        let themeRepository = ThemeRepository(modelContext: modelContext)
        selectedTheme = preferences.defaultThemeId.flatMap { themeRepository.getTheme(byId: $0) }
        selectedFont = preferences.defaultFont
    }

    private func saveIntention() {
        let trimmedText = intentionText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Validation
        guard trimmedText.count >= 3 else {
            validationMessage = "Intention must be at least 3 characters long."
            showingValidationAlert = true
            return
        }
        
        // Check for duplicate
        if viewModel.intentionExists(for: selectedDate, scope: selectedScope) {
            validationMessage = "An intention already exists for this \(selectedScope.rawValue)."
            showingValidationAlert = true
            return
        }
        
        // Create new intention (themeSetAt marks when theme was set, for 7-day stability → curated)
        #if os(macOS)
        let aiGenerated = usedSuggestion
        #else
        let aiGenerated = false
        #endif
        let newIntention = Intention(
            text: trimmedText,
            scope: selectedScope,
            date: selectedDate,
            themeId: selectedTheme?.id,
            themeSetAt: selectedTheme != nil ? Date() : nil,
            customFont: selectedFont,
            aiGenerated: aiGenerated
        )
        
        do {
            try viewModel.addIntention(newIntention)
            dismiss()
        } catch {
            validationMessage = "Failed to save intention: \(error.localizedDescription)"
            showingValidationAlert = true
        }
    }
    
    private func generateAITheme() async {
        guard !intentionText.isEmpty else { return }
        guard ConsentManager.shared.hasAcceptedTerms(modelContext: modelContext) else {
            showingAIConsent = true
            return
        }
        isGeneratingAITheme = true
        
        do {
            let aiTheme = try await APIClient.shared.generateTheme(intentionText: intentionText, modelContext: modelContext)
            try ConsentManager.shared.requireConsent(modelContext: modelContext)
            
            // Convert AI theme to IntentionTheme and save to repository
            let theme = IntentionTheme(
                name: aiTheme.name,
                backgroundColor: aiTheme.backgroundColor,
                textColor: aiTheme.textColor,
                accentColor: aiTheme.accentColor,
                isPreset: false,
                isAIGenerated: true
            )
            
            // Save theme to repository
            let themeRepo = ThemeRepository(modelContext: modelContext)
            try themeRepo.create(theme)
            selectedTheme = theme
        } catch APIClient.APIError.noBaseURL {
            // Backend not configured - show helpful message
            validationMessage = "AI themes are currently unavailable. You can still choose a theme on your device."
            showingValidationAlert = true
        } catch APIClient.APIError.rateLimitExceeded(let retryAfter) {
            if let retryAfter = retryAfter {
                validationMessage = "Rate limit exceeded. Please try again in \(Int(retryAfter)) seconds."
            } else {
                validationMessage = "Rate limit exceeded. Please try again later."
            }
            showingValidationAlert = true
        } catch {
            validationMessage = "Failed to generate AI theme: \(error.localizedDescription)"
            showingValidationAlert = true
        }
        
        isGeneratingAITheme = false
    }
}

#if os(macOS)
struct MacIntentionCreationView: View {
    @EnvironmentObject private var themeManager: AppThemeManager
    @State private var suggestion: PersonalizedIntentionSuggestion?
    let viewModel: IntentionsViewModel
    let startsWithSuggestions: Bool

    var body: some View {
        if startsWithSuggestions && suggestion == nil {
            AIIntentionGeneratorView(themeManager: themeManager, onSelect: { suggestion = $0 })
        } else {
            NewIntentionView(viewModel: viewModel, initialSuggestion: suggestion)
        }
    }
}
#endif

struct IntentionPreviewCard: View {
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var themeManager: AppThemeManager
    let text: String
    let scope: IntentionScope
    let date: Date
    let theme: IntentionTheme?
    let font: String?
    
    init(text: String, scope: IntentionScope, date: Date, theme: IntentionTheme?, font: String?, themeManager: AppThemeManager) {
        self.text = text
        self.scope = scope
        self.date = date
        self.theme = theme
        self.font = font
        self.themeManager = themeManager
    }
    
    private var scopeColor: Color {
        themeManager.accentColor(for: colorScheme).toSwiftUIColor()
    }
    
    private var dateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
    
    private var previewFont: Font {
        guard let fontId = font,
              let fontOption = FontOption.all.first(where: { $0.id == fontId }) else {
            return .system(.body, design: .default)
        }
        return fontOption.font
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(scope.displayName)
                .font(.system(size: 11, weight: .semibold, design: .default))
                .foregroundColor(themeManager.buttonTextColor(for: colorScheme).toSwiftUIColor())
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(scopeColor)
                )
            
            Text(text)
                .font(previewFont)
                .fontWeight(.light)
                .foregroundColor(theme?.textColorValue ?? themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
            
            Text(dateString)
                .font(.system(size: 12, weight: .regular, design: .default))
                .foregroundColor(theme?.textColorValue.opacity(0.8) ?? themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Group {
                if let theme = theme {
                    LinearGradient(
                        gradient: Gradient(colors: [theme.backgroundColorValue, theme.accentColorValue]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                } else {
                    colorScheme == .dark
                        ? themeManager.currentTheme.darkSecondaryButtonBackground.toSwiftUIColor().opacity(0.4)
                        : Color.white.opacity(0.6)
                }
            }
        )
        .cornerRadius(12)
    }
}

#Preview {
    let container = try! ModelContainer(for: Intention.self, IntentionTheme.self, UserPreferences.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let context = container.mainContext
    let viewModel = IntentionsViewModel(modelContext: context)
    NewIntentionView(viewModel: viewModel)
        .modelContainer(container)
}
