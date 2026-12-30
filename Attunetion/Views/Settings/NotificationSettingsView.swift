//
//  NotificationSettingsView.swift
//  Attunetion
//
//  Created by Nathan Fennel on 12/2/25.
//

import SwiftUI
import SwiftData
import UserNotifications
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// View for configuring notification settings with user-friendly controls
struct NotificationSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) var colorScheme
    @EnvironmentObject var themeManager: AppThemeManager
    @Query private var preferencesQuery: [UserPreferences]
    
    // Frequency control
    @State private var frequency: NotificationFrequency = .daily
    
    // Notification types
    @State private var reminderToAddEnabled = true
    @State private var reminderOfIntentionEnabled = false
    @State private var encouragementEnabled = false
    @State private var timeOfDayEnabled = false
    
    // Times
    @State private var morningTime = Date()
    @State private var eveningTime = Date()
    
    // Blackout settings
    @State private var blackoutEnabled = true
    @State private var blackoutStartHour = 22
    @State private var blackoutStartMinute = 0
    @State private var blackoutEndHour = 8
    @State private var blackoutEndMinute = 0
    @State private var blackoutDays: Set<Int> = []
    @ScaledMetric(relativeTo: .body) private var minimumDayWidth = 100.0
    
    // Permission
    @State private var authorizationStatus: UNAuthorizationStatus = .notDetermined
    @State private var isRequestingPermission = false
    @State private var showPermissionAlert = false
    @State private var preferenceError: String?
    @State private var lastSaved: NotificationSettings?
    @Environment(\.scenePhase) private var scenePhase
    
    private var preferences: UserPreferences? {
        preferencesQuery.first
    }
    
    private var preferencesRepository: UserPreferencesRepository {
        UserPreferencesRepository(modelContext: modelContext)
    }
    
    var body: some View {
        ZStack {
            AppBackground(themeManager: themeManager)
            
            Form {
                // Permission Section
                permissionSection
                
                // Frequency
                frequencySection
                
                // Notification Types Section
                notificationTypesSection
                
                // Time Settings Section (shown when time-based is enabled)
                if timeOfDayEnabled || frequency == .twiceDaily {
                    timeSettingsSection
                }
                
                // Quiet Hours Section
                quietHoursSection
                
                if authorizationStatus == .authorized { testSection }
            }
            .scrollContentBackground(.hidden)
            .frame(maxWidth: 740)
        }
        .navigationTitle("Reminders")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            loadSettings()
            lastSaved = draft
            Task {
                await checkAuthorizationStatus()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await checkAuthorizationStatus() } }
        }
        .alert("Could Not Save Preference", isPresented: Binding(
            get: { preferenceError != nil }, set: { if !$0 { preferenceError = nil } }
        )) {
            Button("OK", role: .cancel) { preferenceError = nil }
        } message: { Text(preferenceError ?? "") }
        .onChange(of: draft) { _, settings in
            // Loading existing values is not a request to replace scheduled reminders.
            guard lastSaved != nil, lastSaved != settings else { return }
            saveAndReschedule(settings)
        }
        .alert("Enable Notifications", isPresented: $showPermissionAlert) {
            Button("Open Settings") {
                openSettings()
            }
            Button("Maybe Later", role: .cancel) {}
        } message: {
            Text("To receive reminders, please enable notifications in your device settings.")
        }
    }
    
    // MARK: - Sections
    
    private var permissionSection: some View {
        Section {
            HStack {
                Text("Notifications").font(.headline)
                Spacer()
                statusBadge
            }
            
            if authorizationStatus != .authorized {
                PrimaryButton("Enable Notifications", themeManager: themeManager) {
                    Task {
                        await requestPermission()
                    }
                }
                .disabled(isRequestingPermission)
            }
        }
    }

    private var frequencySection: some View {
        Section {
            Picker("How often?", selection: $frequency) {
                ForEach(NotificationFrequency.allCases, id: \.self) { option in
                    Text(option.displayName).tag(option)
                }
            }
            .accessibilityLabel("Reminder frequency")
        }
    }

    private var notificationTypesSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                NotificationTypeToggle(
                    title: NotificationType.reminderToAdd.displayName,
                    isEnabled: $reminderToAddEnabled,
                    icon: "bell.fill",
                    themeManager: themeManager
                )
                
                NotificationTypeToggle(
                    title: NotificationType.reminderOfIntention.displayName,
                    isEnabled: $reminderOfIntentionEnabled,
                    icon: "eye.fill",
                    themeManager: themeManager
                )
                
                NotificationTypeToggle(
                    title: NotificationType.encouragement.displayName,
                    isEnabled: $encouragementEnabled,
                    icon: "heart.fill",
                    themeManager: themeManager
                )
                
                NotificationTypeToggle(
                    title: NotificationType.timeOfDay.displayName,
                    isEnabled: $timeOfDayEnabled,
                    icon: "clock.fill",
                    themeManager: themeManager
                )
            }
            .padding(.vertical, 4)
        } header: {
            ThemedSectionHeader(text: "Reminder Types", themeManager: themeManager)
        }
    }

    private var timeSettingsSection: some View {
        Section("Timing") {
            if frequency == .twiceDaily {
                DatePicker("Morning", selection: $morningTime, displayedComponents: .hourAndMinute)
                DatePicker("Evening", selection: $eveningTime, displayedComponents: .hourAndMinute)
            } else {
                DatePicker("Preferred time", selection: $morningTime, displayedComponents: .hourAndMinute)
            }
        }
        .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
    }

    private var quietHoursSection: some View {
        Section {
            Toggle("Quiet hours", isOn: $blackoutEnabled)
                .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
            
            if blackoutEnabled {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Don't send reminders between:")
                        .font(.system(size: 15, weight: .regular, design: .default))
                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                    
                    HStack {
                        Text("From")
                            .font(.system(size: 15, weight: .regular, design: .default))
                            .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                        Spacer()
                        Picker("Start hour", selection: $blackoutStartHour) {
                            ForEach(0..<24) { hour in
                                Text(formatHour(hour)).tag(hour)
                            }
                        }
                        .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        Picker("Start minute", selection: $blackoutStartMinute) {
                            ForEach([0, 15, 30, 45], id: \.self) { minute in
                                Text("\(minute)").tag(minute)
                            }
                        }
                        .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                    }
                    
                    HStack {
                        Text("Until")
                            .font(.system(size: 15, weight: .regular, design: .default))
                            .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                        Spacer()
                        Picker("End hour", selection: $blackoutEndHour) {
                            ForEach(0..<24) { hour in
                                Text(formatHour(hour)).tag(hour)
                            }
                        }
                        .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        Picker("End minute", selection: $blackoutEndMinute) {
                            ForEach([0, 15, 30, 45], id: \.self) { minute in
                                Text("\(minute)").tag(minute)
                            }
                        }
                        .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                    }
                    
                    Text("Skip reminders on:")
                        .font(.system(size: 15, weight: .regular, design: .default))
                        .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                        .padding(.top, 8)
                    
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: minimumDayWidth))], spacing: 8) {
                        ForEach(0..<7) { dayIndex in
                            DayToggleButton(
                                dayIndex: dayIndex,
                                isSelected: blackoutDays.contains(dayIndex),
                                themeManager: themeManager
                            ) {
                                #if os(iOS)
                                HapticFeedback.light()
                                #endif
                                if blackoutDays.contains(dayIndex) {
                                    blackoutDays.remove(dayIndex)
                                } else {
                                    blackoutDays.insert(dayIndex)
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        } header: {
            ThemedSectionHeader(text: "Quiet Hours", themeManager: themeManager)
        }
    }
    
    private var testSection: some View {
        Section {
            SecondaryButton("Send a test reminder", themeManager: themeManager) {
                #if os(iOS)
                HapticFeedback.medium()
                #endif
                Task {
                    await NotificationManager.shared.sendTestNotification()
                }
            }
        } header: {
            ThemedSectionHeader(text: "Testing", themeManager: themeManager)
        }
    }
    
    // MARK: - Views
    
    @ViewBuilder
    private var statusBadge: some View {
        switch authorizationStatus {
        case .authorized:
            Label("Enabled", systemImage: "checkmark.circle.fill")
                .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                .font(.subheadline.weight(.medium))
        case .denied:
            Label("Disabled", systemImage: "xmark.circle.fill")
                .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                .font(.subheadline.weight(.medium))
        case .notDetermined:
            Label("Not Set", systemImage: "questionmark.circle.fill")
                .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor().opacity(0.7))
                .font(.subheadline.weight(.medium))
        default:
            Label("Unknown", systemImage: "questionmark.circle")
                .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                .font(.subheadline.weight(.medium))
        }
    }
    
    // MARK: - Methods
    
    private func loadSettings() {
        guard let prefs = preferences else {
            // Set defaults
            morningTime = defaultMorningTime()
            eveningTime = defaultEveningTime()
            return
        }
        
        let settings = prefs.notificationSettings
        
        frequency = settings.frequency
        reminderToAddEnabled = settings.enabledTypes.contains(.reminderToAdd)
        reminderOfIntentionEnabled = settings.enabledTypes.contains(.reminderOfIntention)
        encouragementEnabled = settings.enabledTypes.contains(.encouragement)
        timeOfDayEnabled = settings.enabledTypes.contains(.timeOfDay)
        
        morningTime = settings.morningTime ?? defaultMorningTime()
        eveningTime = settings.eveningTime ?? defaultEveningTime()
        
        blackoutEnabled = settings.blackoutEnabled
        blackoutStartHour = settings.blackoutTime.startHour
        blackoutStartMinute = settings.blackoutTime.startMinute
        blackoutEndHour = settings.blackoutTime.endHour
        blackoutEndMinute = settings.blackoutTime.endMinute
        blackoutDays = settings.blackoutDays
    }
    
    private var draft: NotificationSettings {
        var enabledTypes: Set<NotificationType> = []
        if reminderToAddEnabled { enabledTypes.insert(.reminderToAdd) }
        if reminderOfIntentionEnabled { enabledTypes.insert(.reminderOfIntention) }
        if encouragementEnabled { enabledTypes.insert(.encouragement) }
        if timeOfDayEnabled { enabledTypes.insert(.timeOfDay) }
        
        let blackoutTime = BlackoutTime(
            startHour: blackoutStartHour,
            startMinute: blackoutStartMinute,
            endHour: blackoutEndHour,
            endMinute: blackoutEndMinute
        )
        
        var settings = preferences?.notificationSettings ?? NotificationSettings()
        settings.frequency = frequency
        settings.enabledTypes = enabledTypes
        settings.morningTime = (frequency == .twiceDaily || timeOfDayEnabled) ? morningTime : nil
        settings.eveningTime = frequency == .twiceDaily ? eveningTime : nil
        settings.blackoutEnabled = blackoutEnabled
        settings.blackoutTime = blackoutTime
        settings.blackoutDays = blackoutDays
        return settings
    }

    private func saveAndReschedule(_ settings: NotificationSettings) {
        do {
            try preferencesRepository.updateNotificationSettings(settings)
            lastSaved = settings
        } catch {
            preferenceError = error.localizedDescription
            return
        }
        
        // Reschedule notifications
        Task {
            await NotificationManager.shared.scheduleAllNotifications(settings: settings)
        }
    }
    
    private func requestPermission() async {
        isRequestingPermission = true
        defer { isRequestingPermission = false }
        
        let settings = preferencesRepository.getPreferences()?.notificationSettings ?? NotificationSettings()
        let granted = await NotificationManager.shared.requestAuthorization(scheduling: settings)

        if !granted {
            showPermissionAlert = true
        }
        
        await checkAuthorizationStatus()
    }
    
    private func checkAuthorizationStatus() async {
        authorizationStatus = await NotificationManager.shared.getNotificationStatus()
    }
    
    private func openSettings() {
        #if os(iOS)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
        #elseif os(macOS)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications") {
            NSWorkspace.shared.open(url)
        }
        #endif
    }
    
    private func formatHour(_ hour: Int) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h a"
        let date = Calendar.current.date(bySettingHour: hour % 24, minute: 0, second: 0, of: Date()) ?? Date()
        return formatter.string(from: date)
    }
    
    private func defaultMorningTime() -> Date {
        Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()
    }
    
    private func defaultEveningTime() -> Date {
        Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: Date()) ?? Date()
    }
}

// MARK: - Supporting Views

struct NotificationTypeToggle: View {
    @Environment(\.colorScheme) var colorScheme
    let title: String
    @Binding var isEnabled: Bool
    let icon: String
    @ObservedObject var themeManager: AppThemeManager
    
    var body: some View {
        Toggle(isOn: $isEnabled) {
            Label {
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
            } icon: {
                Image(systemName: icon)
                    .foregroundColor(
                        isEnabled
                            ? themeManager.accentColor(for: colorScheme).toSwiftUIColor()
                            : themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor()
                    )
                    .fixedSize()
                    .accessibilityHidden(true)
            }
        }
        .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
        .padding(.vertical, 6)
    }
}

struct DayToggleButton: View {
    @Environment(\.colorScheme) var colorScheme
    let dayIndex: Int
    let isSelected: Bool
    @ObservedObject var themeManager: AppThemeManager
    let action: () -> Void
    
    private var dayName: String {
        Calendar.current.weekdaySymbols[dayIndex]
    }
    
    var body: some View {
        Button(action: action) {
            Text(dayName)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(
                    isSelected
                        ? themeManager.buttonTextColor(for: colorScheme).toSwiftUIColor()
                        : themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor()
                )
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            isSelected
                                ? themeManager.buttonBackgroundColor(for: colorScheme).toSwiftUIColor()
                                : (colorScheme == .dark
                                    ? themeManager.currentTheme.darkSecondaryButtonBackground.toSwiftUIColor().opacity(0.4)
                                    : Color.white.opacity(0.5))
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(
                            themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor().opacity(isSelected ? 0 : 0.1),
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }
}
