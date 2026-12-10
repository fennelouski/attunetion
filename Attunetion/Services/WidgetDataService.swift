//
//  WidgetDataService.swift
//  Attunetion
//
//  Created for widget data synchronization
//

import Foundation
#if os(visionOS)
import WidgetKit
#endif

/// Simplified intention data for widget display
struct IntentionData: Codable {
    let id: UUID
    let text: String
    let scope: String // IntentionScope raw value
    let scopeDate: Date
    let quote: String?
    let aiGenerated: Bool
    
    /// Mock data for development
    static func mock() -> IntentionData {
        IntentionData(
            id: UUID(),
            text: "Be present with family and focus on meaningful connections",
            scope: "day",
            scopeDate: Date(),
            quote: "Choose a focus, then make space for it.",
            aiGenerated: false
        )
    }
    
    static func mockWeek() -> IntentionData {
        IntentionData(
            id: UUID(),
            text: "Focus on health and meaningful movement",
            scope: "week",
            scopeDate: Date(),
            quote: "Small choices can carry a steady intention.",
            aiGenerated: false
        )
    }
    
    static func mockMonth() -> IntentionData {
        IntentionData(
            id: UUID(),
            text: "Cultivate gratitude and practice mindfulness daily",
            scope: "month",
            scopeDate: Date(),
            quote: "Pause long enough to notice what matters.",
            aiGenerated: true
        )
    }
}

/// Simplified theme data for widget display
struct ThemeData: Codable {
    let backgroundColor: String // Hex color
    let textColor: String // Hex color
    let accentColor: String? // Hex color
    let fontName: String?
    
    /// Mock theme for development
    static func mock() -> ThemeData {
        ThemeData(
            backgroundColor: "#1E3A8A",
            textColor: "#FFFFFF",
            accentColor: "#60A5FA",
            fontName: nil
        )
    }
}

/// User state data for widget empty state logic
struct WidgetUserState: Codable {
    let hasSetIntentionsBefore: Bool
    let lastIntentionDate: Date?
    let daysSinceLastIntention: Int?
    let hasSetMonthlyBefore: Bool
}

/// Service for syncing intention data to App Group for widget access
/// This class is shared between main app and widget extension
class WidgetDataService {
    static let shared = WidgetDataService()
    
    private var appGroupIdentifier: String {
        #if DEBUG && os(visionOS)
        if let string = ProcessInfo.processInfo.environment["ATTUNETION_TEST_STORE"], let id = UUID(uuidString: string) {
            return "attunetion.widget.test." + id.uuidString
        }
        #endif
        return "group.com.nathanfennel.Attunetion"
    }
    #if os(visionOS)
    private let selectionKey = "stillwaterSelectedIntentionID"
    var stillwaterSelectionID: UUID? {
        get { UserDefaults(suiteName: appGroupIdentifier)?.string(forKey: selectionKey).flatMap(UUID.init(uuidString:)) }
        set { UserDefaults(suiteName: appGroupIdentifier)?.set(newValue?.uuidString, forKey: selectionKey) }
    }
    #endif
    private let intentionDataKey = "currentIntentionData"
    private let themeDataKey = "currentThemeData"
    private let frequencyKey = "defaultIntentionFrequency"
    private let userStateKey = "widgetUserState"
    private let widgetThemePreferenceKey = "widgetThemePreference"
    var sentIntention: IntentionWidgetRecord? {
        guard let data = UserDefaults(suiteName: appGroupIdentifier)?.data(forKey: IntentionWidgetRecord.sentKey) else { return nil }
        return try? JSONDecoder().decode(IntentionWidgetRecord.self, from: data)
    }

    private let recordsKey = "widgetIntentionRecordsV1"
    
    private init() {}

    @discardableResult
    func saveSentIntention(_ record: IntentionWidgetRecord) -> Bool {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier),
              container.isFileURL, let defaults = UserDefaults(suiteName: appGroupIdentifier),
              let data = try? JSONEncoder().encode(record) else { return false }
        defaults.set(data, forKey: IntentionWidgetRecord.sentKey)
        return true
    }

    func clearSentIntention(id: UUID) {
        guard sentIntention?.id == id else { return }
        UserDefaults(suiteName: appGroupIdentifier)?.removeObject(forKey: IntentionWidgetRecord.sentKey)
    }

    func saveWidgetRecords(_ records: [IntentionWidgetRecord]) {
        #if os(visionOS)
        let snapshot = StillwaterWidgetSnapshot(selectedID: stillwaterSelectionID, records: records.sorted { $0.id < $1.id })
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let defaults = UserDefaults(suiteName: appGroupIdentifier),
              let data = try? encoder.encode(snapshot),
              data != defaults.data(forKey: StillwaterWidgetSnapshot.key) else { return }
        defaults.set(data, forKey: StillwaterWidgetSnapshot.key)
        if #available(visionOS 26, *), appGroupIdentifier == "group.com.nathanfennel.Attunetion" {
            WidgetCenter.shared.reloadTimelines(ofKind: "IntentionWidget")
        }
        #else
        guard let defaults = UserDefaults(suiteName: appGroupIdentifier),
              let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data, forKey: recordsKey)
        #endif
    }
    
    /// Update widget data with intention and theme data (called from main app)
    func updateWidgetData(intentionData: IntentionData?, themeData: ThemeData?) {
        
        guard let userDefaults = UserDefaults(suiteName: appGroupIdentifier) else {
            print("WidgetDataService: ❌ Failed to access App Group UserDefaults with identifier: \(appGroupIdentifier)")
            print("WidgetDataService: Check that App Group is configured in both app and widget entitlements")
            print("WidgetDataService: App Group identifier: \(appGroupIdentifier)")
            
            // Try to diagnose the issue
            
            return
        }
        
        print("WidgetDataService: ✅ Successfully accessed App Group UserDefaults")
        
        if let intentionData = intentionData {
            do {
                let encoded = try JSONEncoder().encode(intentionData)
                userDefaults.set(encoded, forKey: intentionDataKey)
                
                // Verify it was saved
                if let verifyData = userDefaults.data(forKey: intentionDataKey) {
                    print("WidgetDataService: ✅ Verified: Data exists in UserDefaults (\(verifyData.count) bytes)")
                } else {
                    print("WidgetDataService: ❌ Warning: Data not found immediately after saving")
                }
            } catch {
                print("WidgetDataService: ❌ Failed to encode intention data: \(error)")
            }
        } else {
            userDefaults.removeObject(forKey: intentionDataKey)
            print("WidgetDataService: Removed intention data from UserDefaults")
        }
        
        if let themeData = themeData {
            do {
                let encoded = try JSONEncoder().encode(themeData)
                userDefaults.set(encoded, forKey: themeDataKey)
                print("WidgetDataService: ✅ Saved theme data to UserDefaults")
            } catch {
                print("WidgetDataService: ❌ Failed to encode theme data: \(error)")
            }
        } else {
            userDefaults.removeObject(forKey: themeDataKey)
        }
        
        // Force synchronization
        let syncResult = userDefaults.synchronize()
        print("WidgetDataService: UserDefaults synchronized: \(syncResult)")
        
        // Also try to read it back immediately to verify
        if let verifyData = userDefaults.data(forKey: intentionDataKey) {
            print("WidgetDataService: ✅ Post-sync verification: Data exists (\(verifyData.count) bytes)")
        } else if intentionData != nil {
            print("WidgetDataService: ❌ Post-sync verification: Data NOT found!")
        }
    }
    
    /// Update widget with intention frequency preference
    func updateIntentionFrequency(_ frequency: String) {
        guard let userDefaults = UserDefaults(suiteName: appGroupIdentifier) else {
            print("Failed to access App Group UserDefaults")
            return
        }
        userDefaults.set(frequency, forKey: frequencyKey)
        userDefaults.synchronize()
    }
    
    /// Get current intention data from App Group (for widget)
    func getCurrentIntentionData() -> IntentionData? {
        guard let userDefaults = UserDefaults(suiteName: appGroupIdentifier),
              let data = userDefaults.data(forKey: intentionDataKey),
              let intentionData = try? JSONDecoder().decode(IntentionData.self, from: data) else {
            return nil
        }
        return intentionData
    }
    
    /// Get current theme data from App Group (for widget)
    func getCurrentThemeData() -> ThemeData? {
        guard let userDefaults = UserDefaults(suiteName: appGroupIdentifier),
              let data = userDefaults.data(forKey: themeDataKey),
              let themeData = try? JSONDecoder().decode(ThemeData.self, from: data) else {
            return nil
        }
        return themeData
    }
    
    /// Save user state for widget empty state logic
    func saveUserState(_ state: WidgetUserState) {
        guard let userDefaults = UserDefaults(suiteName: appGroupIdentifier) else {
            print("Failed to access App Group UserDefaults")
            return
        }
        
        if let encoded = try? JSONEncoder().encode(state) {
            userDefaults.set(encoded, forKey: userStateKey)
            userDefaults.synchronize()
        }
    }
    
    /// Get user state for widget empty state logic
    func getUserState() -> WidgetUserState? {
        guard let userDefaults = UserDefaults(suiteName: appGroupIdentifier),
              let data = userDefaults.data(forKey: userStateKey),
              let userState = try? JSONDecoder().decode(WidgetUserState.self, from: data) else {
            return nil
        }
        return userState
    }
    
    /// Get default intention frequency preference
    func getDefaultIntentionFrequency() -> String {
        guard let userDefaults = UserDefaults(suiteName: appGroupIdentifier) else {
            return "monthly"
        }
        return userDefaults.string(forKey: frequencyKey) ?? "monthly"
    }
    
    /// Update widget theme preference (nil = use intention's theme)
    func updateWidgetThemePreference(_ theme: ThemeData?) {
        guard let userDefaults = UserDefaults(suiteName: appGroupIdentifier) else {
            print("Failed to access App Group UserDefaults")
            return
        }
        
        if let theme = theme {
            if let encoded = try? JSONEncoder().encode(theme) {
                userDefaults.set(encoded, forKey: widgetThemePreferenceKey)
            }
        } else {
            userDefaults.removeObject(forKey: widgetThemePreferenceKey)
        }
        userDefaults.synchronize()
    }
    
    /// Get widget theme preference (nil = use intention's theme)
    func getWidgetThemePreference() -> ThemeData? {
        guard let userDefaults = UserDefaults(suiteName: appGroupIdentifier),
              let data = userDefaults.data(forKey: widgetThemePreferenceKey),
              let theme = try? JSONDecoder().decode(ThemeData.self, from: data) else {
            return nil
        }
        return theme
    }
}
