//
//  IntentionWidgetProvider.swift
//  IntentionWidget
//
//  Created by Nathan Fennel on 12/2/25.
//

import Foundation
import WidgetKit

/// Timeline provider for the Intention Widget
struct IntentionWidgetProvider: TimelineProvider {
    typealias Entry = IntentionWidgetEntry
    
    func placeholder(in context: Context) -> Entry { .mock() }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview ? .mock() : timeline(at: Date()).entries[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(timeline(at: Date()))
    }

    private func timeline(at now: Date) -> Timeline<Entry> {
        let data = WidgetDataService.shared
        #if os(visionOS)
        if let snapshot = data.stillwaterSnapshot() {
            // Precompute the first rollover so a placed reminder can change even if
            // WidgetKit defers the next extension launch beyond the local boundary.
            let boundary = IntentionWidgetRecord.nextBoundary(in: snapshot.records, after: now)
            let entries = [now, boundary].map { date in
                let focus = snapshot.focus(at: date)
                let intention = focus.map { IntentionData(id: $0.id, text: $0.text, scope: $0.scope,
                    scopeDate: $0.scopeDate, quote: $0.quote, aiGenerated: $0.aiGenerated) }
                return Entry(date: date, intention: intention, theme: nil)
            }
            return Timeline(entries: entries, policy: .after(boundary))
        }
        #endif
        let entry = Entry(date: now, intention: data.getCurrentIntentionData(),
                          theme: data.getCurrentThemeData() ?? WidgetTheme.ocean)
        return Timeline(entries: [entry], policy: .after(data.nextBoundary(after: now)))
    }
}
