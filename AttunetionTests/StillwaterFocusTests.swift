#if os(visionOS)
import Foundation
import Testing
@testable import Attunetion

@MainActor
struct StillwaterFocusTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        calendar.firstWeekday = 2
        return calendar
    }()

    private var midnight: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 3))!
    }

    @Test func explicitChoicesAndReset() {
        let past = Intention(text: "Remember yesterday", scope: .day, date: midnight.addingTimeInterval(-1))
        let today = Intention(text: "Listen today", scope: .day, date: midnight)
        let future = Intention(text: "Make time tomorrow", scope: .day, date: midnight.addingTimeInterval(86_400))
        let library = [future, today, past]

        expectFocus(past, in: library, selected: past.id, at: midnight)
        expectFocus(future, in: library, selected: future.id, at: midnight)
        expectFocus(today, in: library, selected: nil, at: midnight)
    }

    @Test func calendarRolloverAndMissingChoice() {
        let lastSecond = midnight.addingTimeInterval(-1)
        let yesterday = Intention(text: "Yesterday", scope: .day, date: lastSecond)
        let week = Intention(text: "This week", scope: .week, date: lastSecond)
        let tomorrow = Intention(text: "Tomorrow", scope: .day, date: midnight)

        expectFocus(yesterday, in: [tomorrow, yesterday, week], selected: nil, at: lastSecond)
        expectFocus(tomorrow, in: [tomorrow, yesterday, week], selected: nil, at: midnight)
        expectFocus(week, in: [yesterday, week], selected: nil, at: midnight)
        expectFocus(week, in: [week], selected: yesterday.id, at: midnight)
    }

    @Test func latestCreationBreaksSameDateTie() {
        let older = Intention(text: "Older", scope: .day, date: midnight, createdAt: midnight)
        let newer = Intention(text: "Newer", scope: .day, date: midnight, createdAt: midnight.addingTimeInterval(1))
        expectFocus(newer, in: [newer, older], selected: nil, at: midnight)
        expectFocus(older, in: [newer, older], selected: older.id, at: midnight)
    }

    @Test func emptyLibraryAndNoActivePeriod() {
        let expired = Intention(text: "Expired", scope: .day, date: midnight.addingTimeInterval(-1))
        expectFocus(nil, in: [], selected: nil, at: midnight)
        expectFocus(nil, in: [], selected: expired.id, at: midnight)
        expectFocus(nil, in: [expired], selected: nil, at: midnight)
    }

    private func expectFocus(_ expected: Intention?, in library: [Intention], selected: UUID?, at date: Date) {
        // The app receives the SwiftData query in descending date and creation order.
        // The widget must resolve the same record independently of its serialized order.
        let reminder = StillwaterSelection(intentions: library, selectedID: selected, at: date, calendar: calendar)
        let records = library.reversed().map {
            IntentionWidgetRecord(id: $0.id, text: $0.text, scope: $0.scope.rawValue, scopeDate: $0.date,
                                  quote: nil, aiGenerated: false, backgroundColor: nil, textColor: nil,
                                  accentColor: nil, fontName: nil, createdAt: $0.createdAt)
        }
        let widget = StillwaterWidgetSnapshot(selectedID: selected, records: records).focus(at: date, calendar: calendar)
        #expect(reminder.focus?.id == expected?.id)
        #expect(widget?.id == expected?.id)
        #expect(reminder.focus?.text == widget?.text)
    }
}
#endif
