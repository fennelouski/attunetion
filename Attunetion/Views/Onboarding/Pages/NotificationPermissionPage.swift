//
//  NotificationPermissionPage.swift
//  Attunetion
//
//  Created for onboarding experience
//

import SwiftUI
import SwiftData

/// Fourth page of onboarding - Notification permission request
struct NotificationPermissionPage: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) var colorScheme
    @EnvironmentObject var themeManager: AppThemeManager
    
    let onContinue: () -> Void
    let onSkip: () -> Void
    
    @State private var requestingPermission = false
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Custom background
                AppBackground(themeManager: themeManager)
                
                ScrollView {
                    VStack(spacing: 0) {
                        Spacer()

                        // Main content area
                        VStack(spacing: 32) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 80, weight: .ultraLight))
                                .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())

                            VStack(spacing: 16) {
                                Text(String(localized: "Stay on track with reminders"))
                                    .font(.system(size: 28, weight: .light, design: .default))
                                    .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                                    .fixedSize(horizontal: false, vertical: true)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(nil)

                                Text(String(localized: "Get gentle reminders to set your daily, weekly, or monthly intentions"))
                                    .font(.system(size: 17, weight: .light, design: .default))
                                    .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                                    .fixedSize(horizontal: false, vertical: true)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(nil)
                                    .opacity(0.75)
                                    .padding(.horizontal, 60)
                                    .frame(maxWidth: 700)
                            }
                        }

                        Spacer()

                        // Action buttons
                        VStack(spacing: 20) {
                            PrimaryButton("Enable Notifications", themeManager: themeManager) {
                                requestNotificationPermission()
                            }
                            .disabled(requestingPermission)

                            TextButton("Maybe Later", themeManager: themeManager, action: onContinue)
                                .padding(.top, 4)
                                .disabled(requestingPermission)
                        }
                        .padding(.horizontal, 40)
                        .padding(.bottom, 80)
                    }
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }
    
    func requestNotificationPermission() {
        requestingPermission = true
        Task {
            defer { requestingPermission = false }
            let preferences = UserPreferencesRepository(modelContext: modelContext).getPreferences()
            _ = await NotificationManager.shared.requestAuthorization(
                scheduling: preferences?.notificationSettings ?? NotificationSettings()
            )
            onContinue()
        }
    }
}

#Preview {
    NotificationPermissionPage(
        onContinue: { print("Continue") },
        onSkip: { print("Skip") }
    )
}

