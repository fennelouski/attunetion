import SwiftUI
import WidgetKit

struct SmallWidgetView: View {
    var entry: IntentionWidgetProvider.Entry
    var body: some View { IntentionEditorialWidget(entry: entry, size: .small) }
}

/// One home-screen widget composition; accessories and spatial posters keep
/// their platform-specific implementations.
struct IntentionEditorialWidget: View {
    let entry: IntentionWidgetProvider.Entry
    let size: EditorialWidgetSize
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var theme: ThemeData { entry.theme ?? WidgetTheme.ocean }
    private var scope: IntentionScope? { entry.intention.flatMap { IntentionScope(rawValue:$0.scope.lowercased()) } }
    private var scopeInfo: (String,String) {
        guard let scope else { return (String(localized:"Daily Intention"),"target") }
        switch scope {
        case .day: return (String(localized:"Today"),"sun.max")
        case .week: return (String(localized:"This Week"),"calendar")
        case .month: return (String(localized:"This Month"),"calendar.badge.clock")
        case .season: return (String(localized:"This Season"),"leaf")
        case .year: return (String(localized:"This Year"),"calendar.circle")
        }
    }
    private var placeholder: String {
        guard let state=WidgetDataService.shared.getUserState(), state.hasSetIntentionsBefore else { return String(localized:"Set your first intention") }
        if !state.hasSetMonthlyBefore, let days=state.daysSinceLastIntention, days>=10 { return String(localized:"Try an intention pack to stay focused") }
        return String(localized:"Set your intention for today")
    }
    private var dateLabel: String? {
        guard let intention=entry.intention, let scope else { return nil }
        switch scope {
        case .day: return intention.scopeDate.formatted(.dateTime.month(.abbreviated).day())
        case .week: return scope.dateRangeLabel(for:intention.scopeDate)
        case .month: return intention.scopeDate.formatted(.dateTime.month(.wide).year())
        case .season,.year: return scope.dateRangeLabel(for:intention.scopeDate)
        }
    }
    private var url: URL? {
        if let intention=entry.intention { return URL(string:"dailyintentions://intention/\(intention.id.uuidString)") }
        return URL(string:"dailyintentions://new")
    }
    var body: some View {
        let phase = WidgetDayPhase(date:entry.date)
        let systemInk = renderingMode != .fullColor || !showsBackground
        let artPhase = (reduceMotion || systemInk || WidgetBundledPhoto.find(theme.styleID) != nil || WidgetRemoteCatalog.isRemoteID(theme.styleID)) ? WidgetDayPhase.day : phase
        let scopeInterval = entry.intention.flatMap { scope?.interval(containing:$0.scopeDate) }
        // On iOS 17 WidgetKit provides the margins. No second inset is added.
        WidgetEditorialCard(text:entry.intention?.text ?? placeholder,scopeTitle:scopeInfo.0,scopeIcon:scopeInfo.1,
            dateLabel:dateLabel,quote:entry.intention?.quote,interval:scopeInterval,date:entry.date,theme:theme,size:size,
            usesSystemInk:systemInk,isEmpty:entry.intention == nil)
            .widgetURL(url)
            .containerBackground(for:.widget) {
                WidgetEditorialArtwork(theme:theme,phase:artPhase,allowsCachedPhoto:size != .small && !dynamicTypeSize.isAccessibilitySize && !systemInk,usesSystemBackground:systemInk)
                    .id(artPhase)
                    .transition(.opacity)
                    .animation(reduceMotion ? nil : .easeInOut(duration:0.6), value:artPhase)
            }
    }
}
