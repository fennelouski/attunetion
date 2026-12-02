import Foundation

@main
struct ReminderChecks {
    @MainActor static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!

        func date(_ month: Int, _ day: Int, _ hour: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
        }

        let time = DateComponents(hour: 8, minute: 0)
        let anchor = date(10, 30, 8)
        let first = NotificationManager.everyOtherDayDates(
            anchor: anchor, after: date(10, 29, 12), time: time, calendar: calendar, count: 4
        )
        precondition(first == [date(10, 30, 8), date(11, 1, 8), date(11, 3, 8), date(11, 5, 8)])

        let resumed = NotificationManager.everyOtherDayDates(
            anchor: anchor, after: date(11, 1, 9), time: time, calendar: calendar, count: 2
        )
        precondition(resumed == [date(11, 3, 8), date(11, 5, 8)])
        precondition(first.allSatisfy { calendar.component(.hour, from: $0) == 8 })
        print("PASS: Every-other-day reminders keep their start-date parity and local time across month and daylight-saving boundaries")

        let daily = NotificationManager.reminderDates(matching: time, repeats: true, skipping: [0, 6])
        precondition(daily.compactMap { $0.components.weekday } == [2, 3, 4, 5, 6])
        precondition(daily.allSatisfy { $0.repeats && $0.components.hour == 8 })

        var monthlyTime = time
        monthlyTime.day = 1
        let monthly = NotificationManager.reminderDates(
            matching: monthlyTime, repeats: true, skipping: [0, 6], after: anchor, calendar: calendar
        )
        precondition(!monthly.isEmpty)
        precondition(monthly.allSatisfy {
            guard !$0.repeats, let reminder = calendar.date(from: $0.components) else { return false }
            return calendar.component(.day, from: reminder) == 1 && !calendar.isDateInWeekend(reminder)
        })
        print("PASS: Daily and monthly reminder triggers honor selected quiet days")
    }
}
