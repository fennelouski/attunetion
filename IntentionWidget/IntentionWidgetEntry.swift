//
//  IntentionWidgetEntry.swift
//  IntentionWidget
//
//  Created by Nathan Fennel on 12/2/25.
//

import Foundation
import WidgetKit

/// Timeline entry model for the widget
struct IntentionWidgetEntry: TimelineEntry {
    let date: Date
    let intention: IntentionData?
    let theme: ThemeData?
    
    /// Mock data for development/testing
    static func mock() -> IntentionWidgetEntry {
        IntentionWidgetEntry(
            date: Date(),
            intention: IntentionData.mock(),
            theme: ThemeData.mock()
        )
    }
    
    /// Mock week intention entry
    static func mockWeek() -> IntentionWidgetEntry {
        IntentionWidgetEntry(
            date: Date(),
            intention: IntentionData.mockWeek(),
            theme: ThemeData.mock()
        )
    }
    
    /// Mock month intention entry
    static func mockMonth() -> IntentionWidgetEntry {
        IntentionWidgetEntry(
            date: Date(),
            intention: IntentionData.mockMonth(),
            theme: ThemeData.mock()
        )
    }
    
    /// Empty state entry
    static func empty() -> IntentionWidgetEntry {
        IntentionWidgetEntry(
            date: Date(),
            intention: nil,
            theme: nil
        )
    }
}

/// Simplified intention data for widget display
struct IntentionData: Codable {
    let id: UUID
    let text: String
    let scope: String // "day", "week", "month"
    let scopeDate: Date
    let quote: String?
    let aiGenerated: Bool
    
    /// Mock data for development
    static func mock() -> IntentionData {
        IntentionData(
            id: UUID(),
            text: String(localized: "Be present with family and focus on meaningful connections"),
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
    /// Optional background image URL (e.g. from backend proxy)
    let backgroundImageURL: String?
    let attributionText: String?
    let attributionURL: String?

    init(
        backgroundColor: String,
        textColor: String,
        accentColor: String? = nil,
        fontName: String? = nil,
        backgroundImageURL: String? = nil,
        attributionText: String? = nil,
        attributionURL: String? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.textColor = textColor
        self.accentColor = accentColor
        self.fontName = fontName
        self.backgroundImageURL = backgroundImageURL
        self.attributionText = attributionText
        self.attributionURL = attributionURL
    }
    
    /// Mock theme for development
    static func mock() -> ThemeData {
        ThemeData(
            backgroundColor: "#1E3A8A",
            textColor: "#FFFFFF",
            accentColor: "#60A5FA",
            fontName: nil
        )
    }

    var hasBackgroundImage: Bool {
        (backgroundImageURL ?? "").isEmpty == false
    }
}
