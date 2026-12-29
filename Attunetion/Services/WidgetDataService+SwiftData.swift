//
//  WidgetDataService+SwiftData.swift
//  Attunetion
//
//  Extension for updating widget data from SwiftData models
//

import Foundation
import SwiftData

extension WidgetDataService {
    /// Update widget data from current intention and theme using SwiftData (main app only)
    @MainActor
    func updateWidgetDataFromSwiftData(modelContext: ModelContext, currentIntention: Intention? = nil) {
        print("WidgetDataService: updateWidgetDataFromSwiftData called, currentIntention provided: \(currentIntention != nil)")
        
        let repository = IntentionRepository(modelContext: modelContext)
        let themeRepository = ThemeRepository(modelContext: modelContext)
        
        // Get all intentions to determine user state
        let allIntentions = repository.getAll()
        let hasSetIntentionsBefore = !allIntentions.isEmpty
        
        // Get last intention date
        let lastIntentionDate = allIntentions.max(by: { $0.date < $1.date })?.date
        
        // Check if user has set monthly intention before
        let hasSetMonthlyBefore = allIntentions.contains { $0.scope == .month }
        
        // Calculate days since last intention
        let daysSinceLastIntention: Int? = {
            guard let lastDate = lastIntentionDate else { return nil }
            let calendar = Calendar.current
            let days = calendar.dateComponents([.day], from: lastDate, to: Date()).day ?? 0
            return days
        }()
        
        // Get widget theme preference
        let prefsRepo = UserPreferencesRepository(modelContext: modelContext)
        let prefs = prefsRepo.getPreferences()
        let widgetThemePreference = prefs?.widgetThemeId
        
        // Get app theme for fallback
        let appThemeId = prefs?.appThemeId
        let appTheme: AppTheme? = {
            if let themeIdString = appThemeId,
               let themeId = UUID(uuidString: themeIdString),
               let theme = AppTheme.presetThemes.first(where: { $0.id == themeId }) {
                return theme
            }
            return AppTheme.defaultTheme
        }()
        
        // Always save user state (needed for empty state logic)
        let userState = WidgetUserState(
            hasSetIntentionsBefore: hasSetIntentionsBefore,
            lastIntentionDate: lastIntentionDate,
            daysSinceLastIntention: daysSinceLastIntention,
            hasSetMonthlyBefore: hasSetMonthlyBefore
        )
        saveUserState(userState)

        // A single resolution path for the current/future record and legacy
        // currentThemeData projection. User selection wins consistently.
        func appFallback() -> ThemeData {
            let theme = appTheme ?? AppTheme.defaultTheme
            return ThemeData(backgroundColor: theme.lightBackground.hex ?? "#FAF9F6",
                             textColor: theme.lightPrimaryText.hex ?? "#1A1A1A",
                             accentColor: theme.lightAccent.hex, fontName: nil, styleID: "custom")
        }
        let fallbackTheme = WidgetTheme.preset(for: widgetThemePreference) ?? appFallback()
        saveWidgetFallbackTheme(fallbackTheme)
        var cachedThemes: [UUID: ThemeData] = [:]
        func snapshotTheme(for intention: Intention?) -> ThemeData {
            guard widgetThemePreference == "use_intention", let id = intention?.themeId,
                  let theme = themeRepository.getTheme(byId: id) else { return fallbackTheme }
            if let cached = cachedThemes[id] { return cached }
            var data = ThemeData(backgroundColor: theme.backgroundColor, textColor: theme.textColor,
                                 accentColor: theme.accentColor, fontName: theme.fontName, styleID: "custom",
                                 backgroundImageURL: theme.backgroundImageURL, attributionText: theme.attributionText,
                                 attributionURL: theme.attributionURL)
            if theme.attributionText?.isEmpty == false { data.cachedImageKey = WidgetCachedArtwork.saveExisting(data) }
            cachedThemes[id] = data
            return data
        }
        // Retain current and scheduled future focuses, not merely the one chosen today.
        let now = Date()
        #if os(visionOS)
        let selectedID = stillwaterSelectionID
        #else
        let selectedID: UUID? = nil
        #endif
        saveWidgetRecords(allIntentions.filter { item in
            item.id == selectedID || (item.scope.interval(containing: item.date)?.end ?? .distantPast) > now
        }.map { item in
            let theme = snapshotTheme(for: item)
            return IntentionWidgetRecord(id: item.id, text: item.text, scope: item.scope.rawValue,
                scopeDate: item.date, quote: item.quote, aiGenerated: item.aiGenerated,
                backgroundColor: theme.backgroundColor, textColor: theme.textColor,
                accentColor: theme.accentColor, fontName: item.customFont ?? theme.fontName, createdAt: item.createdAt,
                widgetStyleID: theme.styleID, backgroundImageURL: theme.backgroundImageURL,
                attributionText: theme.attributionText, attributionURL: theme.attributionURL, cachedImageKey: theme.cachedImageKey, remotePhotoSHA256:theme.remotePhotoSHA256)
        })
        
        // Preserve the explicit chosen widget intention across appearance edits.
        // Refresh its presentation metadata without returning to automatic focus.
        if let sent = sentIntention, let chosen = allIntentions.first(where: { $0.id == sent.id }) {
            _ = saveSentIntention(sentWidgetRecord(for: chosen, modelContext: modelContext))
        }
        // Get current intention - use provided one if it's actually current, otherwise query
        let intention: Intention? = {
            if let provided = currentIntention {
                if provided.scope.isCurrent(provided.date) { return provided }
            }
            // Fall back to querying
            return repository.getCurrentDisplayIntention()
        }()
        
        if let intention = intention {
            let intentionData = IntentionData(
                id: intention.id,
                text: intention.text,
                scope: intention.scope.rawValue,
                scopeDate: intention.date,
                quote: intention.quote,
                aiGenerated: intention.aiGenerated
            )
            
            updateWidgetData(intentionData: intentionData, themeData: snapshotTheme(for: intention))
        } else {
            updateWidgetData(intentionData: nil, themeData: fallbackTheme)
        }
    }
}

extension WidgetDataService {
    @MainActor
    func sentWidgetRecord(for intention: Intention, modelContext: ModelContext) -> IntentionWidgetRecord {
        let preferences = UserPreferencesRepository(modelContext: modelContext).getPreferences()
        let appTheme = preferences?.appThemeId.flatMap { UUID(uuidString: $0) }.flatMap { id in AppTheme.presetThemes.first { $0.id == id } } ?? AppTheme.defaultTheme
        var theme = WidgetTheme.preset(for: preferences?.widgetThemeId) ?? ThemeData(
            backgroundColor: appTheme.lightBackground.hex ?? "#FAF9F6", textColor: appTheme.lightPrimaryText.hex ?? "#1A1A1A",
            accentColor: appTheme.lightAccent.hex, fontName: nil, styleID: "custom")
        if preferences?.widgetThemeId == "use_intention", let id = intention.themeId,
           let chosen = ThemeRepository(modelContext: modelContext).getTheme(byId: id) {
            theme = ThemeData(backgroundColor: chosen.backgroundColor, textColor: chosen.textColor,
                              accentColor: chosen.accentColor, fontName: chosen.fontName, styleID: "custom",
                              backgroundImageURL: chosen.backgroundImageURL, attributionText: chosen.attributionText,
                              attributionURL: chosen.attributionURL)
            if chosen.attributionText?.isEmpty == false { theme.cachedImageKey = WidgetCachedArtwork.saveExisting(theme) }
        }
        return IntentionWidgetRecord(id: intention.id, text: intention.text, scope: intention.scope.rawValue,
            scopeDate: intention.date, quote: intention.quote, aiGenerated: intention.aiGenerated,
            backgroundColor: theme.backgroundColor, textColor: theme.textColor,
            accentColor: theme.accentColor, fontName: intention.customFont ?? theme.fontName,
            createdAt: intention.createdAt, widgetStyleID: theme.styleID, backgroundImageURL: theme.backgroundImageURL,
            attributionText: theme.attributionText, attributionURL: theme.attributionURL, cachedImageKey: theme.cachedImageKey, remotePhotoSHA256:theme.remotePhotoSHA256)
    }
}
