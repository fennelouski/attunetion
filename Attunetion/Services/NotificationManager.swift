//
//  NotificationManager.swift
//  Attunetion
//
//  Created for notification permission requests
//

import Foundation
import UserNotifications

/// Manages notification permissions and scheduling
@MainActor
class NotificationManager {
    static let shared = NotificationManager()
    
    private var schedulingTask: Task<Void, Never>?

    private init() {}
    
    /// Request notification authorization from the user
    private func requestAuthorization() async -> Bool {
        do {
            #if os(watchOS)
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .sound]
            )
            #else
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .sound, .badge]
            )
            #endif
            return granted
        } catch {
            print("Error requesting notification authorization: \(error)")
            return false
        }
    }

    func requestAuthorization(scheduling settings: NotificationSettings) async -> Bool {
        guard await requestAuthorization() else { return false }
        await scheduleAllNotifications(settings: settings)
        return true
    }
    
    /// Check current authorization status
    func getAuthorizationStatus() async -> UNAuthorizationStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus
    }
    
    /// Get notification status (alias for getAuthorizationStatus for compatibility)
    func getNotificationStatus() async -> UNAuthorizationStatus {
        return await getAuthorizationStatus()
    }
    
    /// Schedule all notifications based on user settings
    func scheduleAllNotifications(settings: NotificationSettings) async {
        await enqueueScheduleReplacement(settings: settings)
    }

    func cancelAllNotifications() async {
        await enqueueScheduleReplacement(settings: nil)
    }

    private func enqueueScheduleReplacement(settings: NotificationSettings?) async {
        let previous = schedulingTask
        let current = Task {
            await previous?.value
            UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
            guard let settings else { return }
            await replaceScheduledNotifications(settings: settings)
        }
        schedulingTask = current
        await current.value
    }

    private func replaceScheduledNotifications(settings: NotificationSettings) async {
        let status = await getAuthorizationStatus()
        guard status == .authorized || status == .provisional else { return }

        if settings.frequency != .everyOtherDay {
            UserDefaults.standard.removeObject(forKey: "everyOtherDayReminderAnchor")
        }
        
        // If no notification types are enabled, don't schedule anything
        guard !settings.enabledTypes.isEmpty else {
            return
        }
        
        // Schedule based on frequency
        switch settings.frequency {
        case .oncePerMonth:
            await scheduleMonthlyReminders(settings: settings)
        case .twicePerMonth:
            await scheduleBiMonthlyReminders(settings: settings)
        case .oncePerWeek:
            await scheduleWeeklyReminders(settings: settings)
        case .twicePerWeek:
            await scheduleBiWeeklyReminders(settings: settings)
        case .everyOtherDay:
            await scheduleEveryOtherDayReminders(settings: settings)
        case .daily:
            await scheduleDailyReminders(settings: settings)
        case .twiceDaily:
            await scheduleTwiceDailyReminders(settings: settings)
        }
        
        // Also handle legacy settings for backward compatibility
        if settings.dailyEnabled, let time = settings.dailyTime {
            await scheduleDailyNotification(time: time, settings: settings)
        }
        if settings.weeklyEnabled, let time = settings.weeklyTime {
            await scheduleWeeklyNotification(day: settings.weeklyDay, time: time, settings: settings)
        }
        if settings.monthlyEnabled, let time = settings.monthlyTime {
            await scheduleMonthlyNotification(day: settings.monthlyDay, time: time, settings: settings)
        }
    }
    
    // MARK: - Frequency-Based Scheduling
    
    private func scheduleMonthlyReminders(settings: NotificationSettings) async {
        // Schedule for the 1st of each month
        let calendar = Calendar.current
        let morningTime = settings.morningTime ?? defaultMorningTime()
        let components = calendar.dateComponents([.hour, .minute], from: morningTime)
        
        var dateComponents = DateComponents()
        dateComponents.day = 1
        dateComponents.hour = components.hour
        dateComponents.minute = components.minute
        
        await scheduleNotification(
            identifier: "monthly-reminder",
            title: getNotificationTitle(for: settings.enabledTypes),
            body: getNotificationBody(for: settings.enabledTypes, frequency: .oncePerMonth),
            dateComponents: dateComponents,
            settings: settings
        )
    }
    
    private func scheduleBiMonthlyReminders(settings: NotificationSettings) async {
        // Schedule for 1st and 15th of each month
        let calendar = Calendar.current
        let morningTime = settings.morningTime ?? defaultMorningTime()
        let components = calendar.dateComponents([.hour, .minute], from: morningTime)
        
        for day in [1, 15] {
            var dateComponents = DateComponents()
            dateComponents.day = day
            dateComponents.hour = components.hour
            dateComponents.minute = components.minute
            
            await scheduleNotification(
                identifier: "bi-monthly-reminder-\(day)",
                title: getNotificationTitle(for: settings.enabledTypes),
                body: getNotificationBody(for: settings.enabledTypes, frequency: .twicePerMonth),
                dateComponents: dateComponents,
                settings: settings
            )
        }
    }
    
    private func scheduleWeeklyReminders(settings: NotificationSettings) async {
        // Schedule for Sunday of each week
        let calendar = Calendar.current
        let morningTime = settings.morningTime ?? defaultMorningTime()
        let components = calendar.dateComponents([.hour, .minute], from: morningTime)
        
        var dateComponents = DateComponents()
        dateComponents.weekday = 1 // Sunday
        dateComponents.hour = components.hour
        dateComponents.minute = components.minute
        
        await scheduleNotification(
            identifier: "weekly-reminder",
            title: getNotificationTitle(for: settings.enabledTypes),
            body: getNotificationBody(for: settings.enabledTypes, frequency: .oncePerWeek),
            dateComponents: dateComponents,
            settings: settings
        )
    }
    
    private func scheduleBiWeeklyReminders(settings: NotificationSettings) async {
        // Schedule for Sunday and Wednesday
        let calendar = Calendar.current
        let morningTime = settings.morningTime ?? defaultMorningTime()
        let components = calendar.dateComponents([.hour, .minute], from: morningTime)
        
        for weekday in [1, 4] { // Sunday and Wednesday
            var dateComponents = DateComponents()
            dateComponents.weekday = weekday
            dateComponents.hour = components.hour
            dateComponents.minute = components.minute
            
            await scheduleNotification(
                identifier: "bi-weekly-reminder-\(weekday)",
                title: getNotificationTitle(for: settings.enabledTypes),
                body: getNotificationBody(for: settings.enabledTypes, frequency: .twicePerWeek),
                dateComponents: dateComponents,
                settings: settings
            )
        }
    }
    
    private func scheduleEveryOtherDayReminders(settings: NotificationSettings) async {
        let calendar = Calendar.current
        let morningTime = settings.morningTime ?? defaultMorningTime()
        let time = calendar.dateComponents([.hour, .minute], from: morningTime)
        let now = Date()
        let anchorKey = "everyOtherDayReminderAnchor"
        let defaults = UserDefaults.standard
        let anchor = (defaults.object(forKey: anchorKey) as? Date)
            ?? calendar.nextDate(after: now, matching: time, matchingPolicy: .nextTime)
        guard let anchor else { return }
        defaults.set(anchor, forKey: anchorKey)

        // ponytail: 48 pending reminders cover 96 days; replenish on app launch or add a background refresh if longer absence matters.
        for date in Self.everyOtherDayDates(anchor: anchor, after: now, time: time, calendar: calendar, count: 48) {
            let dateComponents = calendar.dateComponents([.year, .month, .day, .weekday, .hour, .minute], from: date)
            await scheduleNotification(
                identifier: "every-other-day-reminder-\(Int(date.timeIntervalSince1970))",
                title: getNotificationTitle(for: settings.enabledTypes),
                body: getNotificationBody(for: settings.enabledTypes, frequency: .everyOtherDay),
                dateComponents: dateComponents,
                settings: settings,
                repeats: false
            )
        }
    }

    static func everyOtherDayDates(
        anchor: Date, after now: Date, time: DateComponents, calendar: Calendar, count: Int
    ) -> [Date] {
        var day = anchor
        var dates: [Date] = []
        while dates.count < count {
            guard let date = calendar.date(bySettingHour: time.hour ?? 8, minute: time.minute ?? 0,
                                           second: 0, of: day) else { break }
            if date > now { dates.append(date) }
            guard let next = calendar.date(byAdding: .day, value: 2, to: day) else { break }
            day = next
        }
        return dates
    }
    
    private func scheduleDailyReminders(settings: NotificationSettings) async {
        let calendar = Calendar.current
        let morningTime = settings.morningTime ?? defaultMorningTime()
        let components = calendar.dateComponents([.hour, .minute], from: morningTime)
        
        var dateComponents = DateComponents()
        dateComponents.hour = components.hour
        dateComponents.minute = components.minute
        
        await scheduleNotification(
            identifier: "daily-reminder",
            title: getNotificationTitle(for: settings.enabledTypes),
            body: getNotificationBody(for: settings.enabledTypes, frequency: .daily),
            dateComponents: dateComponents,
            settings: settings
        )
    }
    
    private func scheduleTwiceDailyReminders(settings: NotificationSettings) async {
        let calendar = Calendar.current
        let morningTime = settings.morningTime ?? defaultMorningTime()
        let eveningTime = settings.eveningTime ?? defaultEveningTime()
        
        let morningComponents = calendar.dateComponents([.hour, .minute], from: morningTime)
        let eveningComponents = calendar.dateComponents([.hour, .minute], from: eveningTime)
        
        // Morning reminder
        var morningDateComponents = DateComponents()
        morningDateComponents.hour = morningComponents.hour
        morningDateComponents.minute = morningComponents.minute
        
        await scheduleNotification(
            identifier: "twice-daily-morning",
            title: getNotificationTitle(for: settings.enabledTypes, isMorning: true),
            body: getNotificationBody(for: settings.enabledTypes, frequency: .twiceDaily, isMorning: true),
            dateComponents: morningDateComponents,
            settings: settings
        )
        
        // Evening reminder
        var eveningDateComponents = DateComponents()
        eveningDateComponents.hour = eveningComponents.hour
        eveningDateComponents.minute = eveningComponents.minute
        
        await scheduleNotification(
            identifier: "twice-daily-evening",
            title: getNotificationTitle(for: settings.enabledTypes, isMorning: false),
            body: getNotificationBody(for: settings.enabledTypes, frequency: .twiceDaily, isMorning: false),
            dateComponents: eveningDateComponents,
            settings: settings
        )
    }
    
    // MARK: - Helper Methods
    
    private func scheduleNotification(
        identifier: String,
        title: String,
        body: String,
        dateComponents: DateComponents,
        settings: NotificationSettings,
        repeats: Bool = true,
        category: String? = nil
    ) async {
        if settings.blackoutEnabled && isInBlackoutPeriod(dateComponents: dateComponents, settings: settings) {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = category ?? (settings.enabledTypes.contains(.reminderToAdd)
            ? "DAILY_INTENTION" : "GENERAL_REMINDER")

        let dates = Self.reminderDates(
            matching: dateComponents,
            repeats: repeats,
            skipping: settings.blackoutEnabled ? settings.blackoutDays : []
        )
        for (index, date) in dates.enumerated() {
            let trigger = UNCalendarNotificationTrigger(dateMatching: date.components, repeats: date.repeats)
            let requestID = dates.count == 1 ? identifier : "\(identifier)-\(index)"
            let request = UNNotificationRequest(identifier: requestID, content: content, trigger: trigger)
            do {
                try await UNUserNotificationCenter.current().add(request)
            } catch {
                print("Error scheduling notification \(requestID): \(error)")
            }
        }
    }

    static func reminderDates(
        matching components: DateComponents,
        repeats: Bool,
        skipping skippedDays: Set<Int>,
        after now: Date = Date(),
        calendar: Calendar = .current
    ) -> [(components: DateComponents, repeats: Bool)] {
        guard !skippedDays.isEmpty else { return [(components, repeats)] }
        if let weekday = components.weekday {
            return skippedDays.contains(weekday - 1) ? [] : [(components, repeats)]
        }
        guard repeats else { return [(components, false)] }
        if components.day == nil {
            return (1...7).filter { !skippedDays.contains($0 - 1) }.map { weekday in
                var weekly = components
                weekly.weekday = weekday
                return (weekly, true)
            }
        }

        // Month dates rotate through weekdays. Schedule the next eight occurrences
        // individually so quiet days can be honored within the pending reminder limit.
        var next = now
        var result: [(DateComponents, Bool)] = []
        for _ in 0..<8 {
            guard let date = calendar.nextDate(after: next, matching: components, matchingPolicy: .nextTime) else { break }
            next = date
            if !skippedDays.contains(calendar.component(.weekday, from: date) - 1) {
                let exact = calendar.dateComponents([.era, .year, .month, .day, .hour, .minute], from: date)
                result.append((exact, false))
            }
        }
        return result
    }

    private func isInBlackoutPeriod(dateComponents: DateComponents, settings: NotificationSettings) -> Bool {
        guard let hour = dateComponents.hour, let minute = dateComponents.minute else {
            return false
        }
        
        let notificationMinutes = hour * 60 + minute
        let blackoutStartMinutes = settings.blackoutTime.startHour * 60 + settings.blackoutTime.startMinute
        let blackoutEndMinutes = settings.blackoutTime.endHour * 60 + settings.blackoutTime.endMinute
        
        // Handle blackout that spans midnight
        if blackoutStartMinutes > blackoutEndMinutes {
            return notificationMinutes >= blackoutStartMinutes || notificationMinutes < blackoutEndMinutes
        } else {
            return notificationMinutes >= blackoutStartMinutes && notificationMinutes < blackoutEndMinutes
        }
    }
    
    private func getNotificationTitle(for types: Set<NotificationType>, isMorning: Bool = true) -> String {
        if types.contains(.reminderToAdd) {
            return isMorning ? String(localized: "Time to set your intention") : String(localized: "Evening check-in")
        } else if types.contains(.reminderOfIntention) {
            return String(localized: "Your intention for today")
        } else if types.contains(.encouragement) {
            return String(localized: "A little encouragement")
        } else {
            return String(localized: "Daily reminder")
        }
    }
    
    private func getNotificationBody(for types: Set<NotificationType>, frequency: NotificationFrequency, isMorning: Bool = true) -> String {
        var messages: [String] = []
        
        if types.contains(.reminderToAdd) {
            if frequency == .twiceDaily {
                messages.append(isMorning ? String(localized: "What's your intention for today?") : String(localized: "How did today go?"))
            } else {
                messages.append(String(localized: "What do you want to focus on?"))
            }
        }
        
        if types.contains(.reminderOfIntention) {
            messages.append(String(localized: "Remember your intention for today"))
        }
        
        if types.contains(.encouragement) {
            let encouragements = [
                String(localized: "You've got this!"),
                String(localized: "Keep going!"),
                String(localized: "You're doing great!"),
                String(localized: "Stay focused on what matters")
            ]
            messages.append(encouragements.randomElement() ?? String(localized: "Keep it up!"))
        }
        
        return messages.joined(separator: " • ")
    }
    
    private func defaultMorningTime() -> Date {
        Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()
    }
    
    private func defaultEveningTime() -> Date {
        Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: Date()) ?? Date()
    }
    
    private func scheduleDailyNotification(time: Date, settings: NotificationSettings) async {
        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        await scheduleNotification(
            identifier: "daily-intention-reminder",
            title: String(localized: "Set Your Daily Intention"),
            body: String(localized: "What's your intention for today?"),
            dateComponents: components,
            settings: settings,
            category: "DAILY_INTENTION"
        )
    }

    private func scheduleWeeklyNotification(day: Int, time: Date, settings: NotificationSettings) async {
        var components = Calendar.current.dateComponents([.hour, .minute], from: time)
        components.weekday = day + 1
        await scheduleNotification(
            identifier: "weekly-intention-reminder",
            title: String(localized: "Set Your Weekly Intention"),
            body: String(localized: "What's your intention for this week?"),
            dateComponents: components,
            settings: settings,
            category: "WEEKLY_INTENTION"
        )
    }

    private func scheduleMonthlyNotification(day: Int, time: Date, settings: NotificationSettings) async {
        var components = Calendar.current.dateComponents([.hour, .minute], from: time)
        components.day = min(day, 28)
        await scheduleNotification(
            identifier: "monthly-intention-reminder",
            title: String(localized: "Set Your Monthly Intention"),
            body: String(localized: "What's your intention for this month?"),
            dateComponents: components,
            settings: settings,
            category: "MONTHLY_INTENTION"
        )
    }

    /// Send a test notification
    func sendTestNotification() async {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Test Notification")
        content.body = String(localized: "This is a test notification from Attunetion.")
        content.sound = .default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "test-notification-\(UUID().uuidString)", content: content, trigger: trigger)
        
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            print("Error sending test notification: \(error)")
        }
    }
    
    /// Setup notification categories with actions
    func setupNotificationCategories() async {
        // Daily intention category
        let dailySetAction = UNTextInputNotificationAction(
            identifier: "SET_INTENTION_ACTION",
            title: String(localized: "Set Intention"),
            options: [],
            textInputButtonTitle: String(localized: "Set"),
            textInputPlaceholder: String(localized: "Enter your intention...")
        )
        let dailySkipAction = UNNotificationAction(
            identifier: "SKIP_ACTION",
            title: String(localized: "Skip"),
            options: []
        )
        let dailyCategory = UNNotificationCategory(
            identifier: "DAILY_INTENTION",
            actions: [dailySetAction, dailySkipAction],
            intentIdentifiers: [],
            options: []
        )
        
        // Weekly intention category
        let weeklySetAction = UNTextInputNotificationAction(
            identifier: "SET_INTENTION_ACTION",
            title: String(localized: "Set Intention"),
            options: [],
            textInputButtonTitle: String(localized: "Set"),
            textInputPlaceholder: String(localized: "Enter your intention...")
        )
        let weeklySkipAction = UNNotificationAction(
            identifier: "SKIP_ACTION",
            title: String(localized: "Skip"),
            options: []
        )
        let weeklyCategory = UNNotificationCategory(
            identifier: "WEEKLY_INTENTION",
            actions: [weeklySetAction, weeklySkipAction],
            intentIdentifiers: [],
            options: []
        )
        
        // Monthly intention category
        let monthlySetAction = UNTextInputNotificationAction(
            identifier: "SET_INTENTION_ACTION",
            title: String(localized: "Set Intention"),
            options: [],
            textInputButtonTitle: String(localized: "Set"),
            textInputPlaceholder: String(localized: "Enter your intention...")
        )
        let monthlySkipAction = UNNotificationAction(
            identifier: "SKIP_ACTION",
            title: String(localized: "Skip"),
            options: []
        )
        let monthlyCategory = UNNotificationCategory(
            identifier: "MONTHLY_INTENTION",
            actions: [monthlySetAction, monthlySkipAction],
            intentIdentifiers: [],
            options: []
        )
        
        let center = UNUserNotificationCenter.current()
        center.setNotificationCategories([dailyCategory, weeklyCategory, monthlyCategory])
    }
}
