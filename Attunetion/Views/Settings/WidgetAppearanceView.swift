//
//  WidgetAppearanceView.swift
//  Attunetion
//
//  Created for widget appearance customization
//

import SwiftUI
import SwiftData
import WidgetKit

struct WidgetAppearanceView: View {
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var themeManager: AppThemeManager
    @Query private var preferencesQuery: [UserPreferences]
    @State private var selectedThemeId: String?
    
    private var preferences: UserPreferences? {
        preferencesQuery.first
    }
    
    private struct ThemeChoice: Identifiable {
        let selectionID: String?
        let name: String
        let theme: ThemeData?
        var id: String { selectionID ?? "use_app" }
    }
    // Widget theme options
    private var widgetThemes: [ThemeChoice] {
        var themes: [ThemeChoice] = []
        
        // First option: Use App Theme (nil = default)
        if let appTheme = themeManager.currentTheme.lightBackground.hex,
           let textColor = themeManager.currentTheme.lightPrimaryText.hex {
            themes.append(ThemeChoice(
                selectionID: nil,
                name: String(localized: "Use App Theme"),
                theme: ThemeData(
                    backgroundColor: appTheme,
                    textColor: textColor,
                    accentColor: themeManager.currentTheme.lightAccent.hex,
                    fontName: nil, styleID: "custom"
                )
            ))
        }
        
        // Current intention theme, when present, uses the same preview renderer.
        let current = IntentionRepository(modelContext: modelContext).getCurrentDisplayIntention()
        let selected = current?.themeId.flatMap { ThemeRepository(modelContext: modelContext).getTheme(byId: $0) }
        let intentionTheme = selected.map { theme -> ThemeData in
            var data = ThemeData(backgroundColor: theme.backgroundColor, textColor: theme.textColor,
                                 accentColor: theme.accentColor, fontName: theme.fontName, styleID: "custom",
                                 backgroundImageURL: theme.backgroundImageURL, attributionText: theme.attributionText,
                                 attributionURL: theme.attributionURL)
            if let url = theme.backgroundImageURL.flatMap({ URL(string: $0) }) { data.cachedImageKey = WidgetCachedArtwork.identity(for: url) }
            return data
        }
        themes.append(ThemeChoice(selectionID: "use_intention", name: String(localized: "Use Intention Theme"), theme: intentionTheme ?? themes.first?.theme))
        themes.append(ThemeChoice(selectionID: "ocean", name: String(localized: "Ocean"), theme: WidgetTheme.ocean))
        themes.append(ThemeChoice(selectionID: "sunset", name: String(localized: "Sunset"), theme: WidgetTheme.sunset))
        themes.append(ThemeChoice(selectionID: "forest", name: String(localized: "Forest"), theme: WidgetTheme.forest))
        themes.append(ThemeChoice(selectionID: "minimal", name: String(localized: "Minimal"), theme: WidgetTheme.minimal))
        themes.append(ThemeChoice(selectionID: "midnight", name: String(localized: "Midnight"), theme: WidgetTheme.midnight))
        themes.append(ThemeChoice(selectionID: "linen", name: String(localized: "Linen"), theme: WidgetTheme.linen))
        themes.append(ThemeChoice(selectionID: "clay", name: String(localized: "Clay"), theme: WidgetTheme.clay))
        themes.append(ThemeChoice(selectionID: "dawn", name: String(localized: "Dawn"), theme: WidgetTheme.dawn))

        return themes
    }
    
    var body: some View {
        ZStack {
            AppBackground(themeManager: themeManager)
            
            List {
                Section {
                    ForEach(widgetThemes) { themeOption in
                        Button(action: {
                            #if os(iOS)
                            HapticFeedback.light()
                            #endif
                            selectedThemeId = themeOption.selectionID
                            saveWidgetTheme(themeOption.selectionID)
                            // Reload widgets
                            #if os(iOS)
                            WidgetCenter.shared.reloadAllTimelines()
                            #endif
                        }) {
                            Group {
                                if dynamicTypeSize.isAccessibilitySize {
                                    VStack(alignment: .leading, spacing: 12) {
                                        choiceLabel(themeOption)
                                        choicePreview(themeOption)
                                    }
                                } else {
                                    HStack(spacing: 16) {
                                        choicePreview(themeOption)
                                        choiceLabel(themeOption)
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(themeOption.name)
                        .accessibilityValue(selectedThemeId == themeOption.selectionID ? String(localized: "Selected") : "")
                    }
                } header: {
                    ThemedSectionHeader(text: "Widget Appearance", themeManager: themeManager)
                } footer: {
                    ThemedSectionFooter(text: "Choose how your widget looks. Changes apply to all widget sizes.", themeManager: themeManager)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 740)
        }
        .navigationTitle(String(localized: "Widget Appearance"))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            // Load current selection
            // nil = use app theme (default), "use_intention" = use intention theme, or specific theme name
            if let prefs = preferences {
                selectedThemeId = prefs.widgetThemeId // nil means use app theme
            } else {
                selectedThemeId = nil // Default to app theme
            }
        }
    }
    
    @ViewBuilder
    private func choicePreview(_ option: ThemeChoice) -> some View {
        Group {
            if let theme = option.theme {
                WidgetPreviewCard(theme: theme, name: option.name)
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.gray.opacity(0.2))
                    .overlay(Text(String(localized: "Dynamic")).font(.caption).foregroundStyle(.secondary))
            }
        }
        .frame(width: 120, height: 120)
        .accessibilityHidden(true)
    }

    private func choiceLabel(_ option: ThemeChoice) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(option.name)
                    .font(.body.weight(.medium))
                    .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                if option.selectionID == nil {
                    Text(String(localized: "Widget matches your app theme"))
                        .font(.footnote)
                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                } else if option.selectionID == "use_intention" {
                    Text(String(localized: "Widget matches your intention's theme"))
                        .font(.footnote)
                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if selectedThemeId == option.selectionID {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                    .fixedSize()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func saveWidgetTheme(_ themeId: String?) {
        let prefsRepo = UserPreferencesRepository(modelContext: modelContext)
        let prefs = prefsRepo.getOrCreatePreferences()
        prefs.widgetThemeId = themeId
        
        // Update widget data service
        if themeId == nil {
            // Use app theme - will be handled by widget data service
            WidgetDataService.shared.updateWidgetThemePreference(nil)
        } else if themeId == "use_intention" {
            // Use intention's theme - will be handled by widget data service
            WidgetDataService.shared.updateWidgetThemePreference(nil)
        } else {
            // Use selected preset theme
            if let themeOption = widgetThemes.first(where: { $0.selectionID == themeId }) {
                WidgetDataService.shared.updateWidgetThemePreference(themeOption.theme)
            }
        }
        
        try? prefsRepo.update(prefs)
        
        // Reload widget data to apply changes
        WidgetDataService.shared.updateWidgetDataFromSwiftData(modelContext: modelContext)
    }
}

struct WidgetPreviewCard: View {
    let theme: ThemeData
    let name: String
    var body: some View {
        let now = Date()
        WidgetEditorialCard(text:String(localized:"Be present with family and focus on meaningful connections"),
                            scopeTitle:String(localized:"Today"),scopeIcon:"sun.max",dateLabel:now.formatted(.dateTime.month(.abbreviated).day()),
                            quote:nil,interval:Calendar.current.dateInterval(of:.day,for:now),date:now,theme:theme,
                            size:.small,usesSystemInk:false,previewStaticProgress:true)
            .padding(12)
            .background { WidgetEditorialArtwork(theme:theme,phase:WidgetDayPhase(date:now),allowsCachedPhoto:false) }
            .clipShape(RoundedRectangle(cornerRadius:20,style:.continuous))
    }
}

#Preview {
    NavigationStack {
        WidgetAppearanceView()
            .modelContainer(for: UserPreferences.self, inMemory: true)
            .environmentObject(AppThemeManager())
    }
}

