//
//  IntentionWidget.swift
//  IntentionWidget
//
//  Created by Nathan Fennel on 12/2/25.
//

import WidgetKit
import SwiftUI

@main
struct IntentionWidget: Widget {
    let kind: String = "IntentionWidget"
    
    var body: some WidgetConfiguration {
        #if os(visionOS)
        StaticConfiguration(kind: kind, provider: IntentionWidgetProvider()) { entry in
            SpatialPosterWidgetView(entry: entry)
        }
        .configurationDisplayName("Intention Reminder")
        .description("Keep your chosen intention in view on a wall or table.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLargePortrait])
        .supportedMountingStyles([.recessed, .elevated])
        .widgetTexture(.paper)
        #else
        var families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge]
        #if os(iOS) || os(watchOS)
        families.append(contentsOf: [.accessoryRectangular, .accessoryCircular, .accessoryInline])
        #endif
        return StaticConfiguration(kind: kind, provider: IntentionWidgetProvider()) { entry in
            IntentionWidgetView(entry: entry)
        }
        .configurationDisplayName("Daily Intention")
        .description("Keep your day, week, month, season or year intention in view.")
        .supportedFamilies(families)
        #endif
    }
}

#Preview(as: .systemSmall) {
    IntentionWidget()
} timeline: {
    IntentionWidgetEntry.mock()
    IntentionWidgetEntry.empty()
}

#Preview(as: .systemMedium) {
    IntentionWidget()
} timeline: {
    IntentionWidgetEntry.mock()
    IntentionWidgetEntry.mockWeek()
    IntentionWidgetEntry.empty()
}

#Preview(as: .systemLarge) {
    IntentionWidget()
} timeline: {
    IntentionWidgetEntry.mock()
    IntentionWidgetEntry.mockMonth()
    IntentionWidgetEntry.empty()
}

#if os(visionOS)
#Preview(as: .systemExtraLargePortrait) {
    IntentionWidget()
} timeline: {
    IntentionWidgetEntry.mock()
    IntentionWidgetEntry.empty()
}
#endif
