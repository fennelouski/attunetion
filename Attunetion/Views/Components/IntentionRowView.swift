//
//  IntentionRowView.swift
//  Attunetion
//
//  Created by Nathan Fennel on 12/2/25.
//

import SwiftUI
import SwiftData

struct IntentionRowView: View {
    @Environment(\.colorScheme) var colorScheme
    let intention: Intention
    @ObservedObject var themeManager: AppThemeManager
    let style: IntentionListStyle
    let intentionTheme: IntentionTheme?

    init(intention: Intention, themeManager: AppThemeManager, style: IntentionListStyle = .cards, intentionTheme: IntentionTheme? = nil) {
        self.intention = intention
        self.themeManager = themeManager
        self.style = style
        self.intentionTheme = intentionTheme
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var ink: Color {
        themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor()
    }

    private var accent: Color {
        themeManager.accentColor(for: colorScheme).toSwiftUIColor()
    }

    private var period: String {
        intention.scope.isCurrent(intention.date) ? intention.scope.currentTitle : intention.scope.displayName
    }

    var body: some View {
        HStack(spacing: 14) {
            if !typeSize.isAccessibilitySize {
                Image(systemName: intention.scope.stillwaterSymbol)
                    .font(.title3)
                    .foregroundStyle(accent)
                    .frame(width: 44, height: 44)
                    .background(accent.opacity(0.10), in: Circle())
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(intention.text)
                    .font(.system(.body, design: FontOption.option(for: intention.customFont)?.design ?? .default,
                                  weight: .medium))
                    .foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    if let intentionTheme {
                        Circle()
                            .fill(intentionTheme.backgroundColorValue)
                            .overlay(Circle().strokeBorder(intentionTheme.accentColorValue, lineWidth: 2))
                            .frame(width: 13, height: 13)
                            .accessibilityLabel(intentionTheme.name)
                    }
                    Text("\(period) · \(intention.date.formatted(date: .abbreviated, time: .omitted))")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.subheadline)
                .foregroundStyle(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if intention.aiGenerated {
                Image(systemName: "sparkles").foregroundStyle(accent).accessibilityLabel("Suggested")
            }
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ink.opacity(0.6))
                .accessibilityHidden(true)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, style == .cards ? 16 : 0)
        .background {
            if style == .cards {
                let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                shape.fill(colorScheme == .dark ? Color.white.opacity(0.055) : Color.white.opacity(0.88))
                    .overlay(shape.strokeBorder(ink.opacity(0.09)))
            }
        }
        .contentShape(.rect)
    }
}

#Preview {
    let container = try! ModelContainer(for: Intention.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let _ = container.mainContext
    
    // Create sample intentions for preview
    let intention1 = Intention(text: "Be present with family", scope: .day, date: Date())
    let intention2 = Intention(text: "Focus on health and wellness", scope: .week, date: Date())
    let intention3 = Intention(text: "Build meaningful connections", scope: .month, date: Date())
    
    VStack(spacing: 12) {
        IntentionRowView(intention: intention1, themeManager: AppThemeManager())
        IntentionRowView(intention: intention2, themeManager: AppThemeManager())
        IntentionRowView(intention: intention3, themeManager: AppThemeManager())
    }
    .padding()
    .background(AppBackground(themeManager: AppThemeManager()))
    .modelContainer(container)
}
