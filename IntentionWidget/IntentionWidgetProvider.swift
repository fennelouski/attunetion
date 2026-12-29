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
        if let record = data.sentIntention {
            let intention = IntentionData(id: record.id, text: record.text, scope: record.scope,
                scopeDate: record.scopeDate, quote: record.quote, aiGenerated: record.aiGenerated)
            let theme: ThemeData?
            #if os(visionOS)
            theme = nil // The spatial poster uses its own material and typography.
            #else
            if let background = record.backgroundColor, let text = record.textColor {
                theme = ThemeData(backgroundColor: background, textColor: text,
                    accentColor: record.accentColor, fontName: record.fontName, styleID: record.widgetStyleID,
                    backgroundImageURL: record.backgroundImageURL, attributionText: record.attributionText,
                    attributionURL: record.attributionURL, cachedImageKey: record.cachedImageKey, remotePhotoSHA256:record.remotePhotoSHA256)
            } else {
                theme = WidgetTheme.ocean
            }
            #endif
            #if os(visionOS)
            return Timeline(entries: [Entry(date: now, intention: intention, theme: theme)], policy: .never)
            #else
            // Explicit pin remains the same across all civil-clock updates; do
            // not automatically swap it at a day or scope boundary.
            let midnight = Calendar.current.dateInterval(of: .day, for: now)?.end ?? now.addingTimeInterval(3600)
            var dates = [now] + WidgetDayPhase.futureChanges(after:now,before:midnight)
            if midnight.timeIntervalSince(dates.last ?? now) >= 300 { dates.append(midnight) }
            return Timeline(entries:dates.map { Entry(date:$0,intention:intention,theme:theme) },policy:.after(midnight))
            #endif
        }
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
        #if !os(visionOS)
        let boundary = data.nextBoundary(after: now)
        let localMidnight = Calendar.current.dateInterval(of: .day, for: now)?.end ?? boundary
        let limit = min(boundary, localMidnight)
        // Bounded entries at real civil-clock phases; the first scope rollover
        // is also precomputed when the spacing permits, rather than assuming an
        // on-time background launch from WidgetKit.
        var dates = [now] + WidgetDayPhase.futureChanges(after: now, before: limit)
        if boundary <= localMidnight, boundary.timeIntervalSince(dates.last ?? now) >= 300 { dates.append(boundary) }
        let entries = dates.map { date in
            Entry(date: date, intention: data.getCurrentIntentionData(at: date), theme: data.getCurrentThemeData(at: date) ?? WidgetTheme.ocean)
        }
        return Timeline(entries: entries, policy: .after(limit))
        #else
        let entry = Entry(date: now, intention: data.getCurrentIntentionData(at: now), theme: data.getCurrentThemeData(at: now) ?? WidgetTheme.ocean)
        return Timeline(entries: [entry], policy: .after(data.nextBoundary(after: now)))
        #endif
    }
}
