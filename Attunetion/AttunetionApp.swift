//
//  AttunetionApp.swift
//  Attunetion
//
//  Created by Nathan Fennel on 12/2/25.
//

import SwiftUI
import SwiftData
import UserNotifications

@main
struct AttunetionApp: App {
    #if os(watchOS)
    @State private var showOnboarding = true
    @State private var onboardingCompletionID = UUID()
    #endif

    #if os(visionOS)
    @State private var stillwater = StillwaterSession()
    @State private var didStartSpatialServices = false
    #endif

    private static var testStoreID: UUID? {
        #if DEBUG && (targetEnvironment(simulator) || os(macOS))
        ProcessInfo.processInfo.environment["ATTUNETION_TEST_STORE"].flatMap(UUID.init(uuidString:))
        #else
        nil
        #endif
    }

    var sharedModelContainer: ModelContainer = {
        // Versioned schema preserves the existing app-private store.
        let cloudKitConfig = ModelConfiguration(
            isStoredInMemoryOnly: false,
            groupContainer: .none,
            cloudKitDatabase: .automatic
        )

        func makeContainer(config: ModelConfiguration) throws -> ModelContainer {
            try ModelContainer(
                for: AttunetionSchemaV1.Intention.self,
                AttunetionSchemaV1.IntentionTheme.self,
                AttunetionSchemaV1.UserPreferences.self,
                AttunetionSchemaV1.UserProfile.self,
                AttunetionSchemaV1.IntentionFeedback.self,
                migrationPlan: AttunetionMigrationPlan.self,
                configurations: config
            )
        }

        #if DEBUG && (targetEnvironment(simulator) || os(macOS))
        if let testStoreID = Self.testStoreID {
            let url = URL.cachesDirectory.appending(path: "Attunetion-\(testStoreID.uuidString).store")
            let container = try! makeContainer(config: ModelConfiguration(url: url, cloudKitDatabase: .none))
            let fixture = ProcessInfo.processInfo.environment["ATTUNETION_TEST_LIBRARY"]
            if fixture == "1" || fixture == "store" {
                let repository = IntentionRepository(modelContext: container.mainContext)
                if repository.getAll().isEmpty {
                    let today = Date()
                    if fixture == "store" {
                        let theme = PresetThemes.getAll()[0]
                        try! ThemeRepository(modelContext: container.mainContext).create(theme)
                        try! repository.create([
                            Intention(text: String(localized: "Be present"), scope: .day, date: today, themeId: theme.id, customFont: "serif"),
                            Intention(text: String(localized: "Create space for reading"), scope: .week, date: today),
                            Intention(text: String(localized: "Focus on what matters most"), scope: .month, date: today),
                        ])
                    } else {
                        try! repository.create([
                            Intention(text: "Practice mindful listening", scope: .day, date: today),
                            Intention(text: "Make time for movement", scope: .week, date: today),
                            Intention(text: "Stay curious", scope: .month, date: today),
                        ])
                    }
                }
            }
            return container
        }
        #endif

        do {
            let container = try makeContainer(config: cloudKitConfig)

            // Populate preset themes on first launch
            Task { @MainActor in
                let context = container.mainContext
                let themeRepo = ThemeRepository(modelContext: context)
                try? PresetThemes.populatePresetThemes(in: themeRepo)
            }

            return container
        } catch {
            // Retry with local-only store so migration can run without CloudKit validation
            do {
                let localConfig = ModelConfiguration(
                    isStoredInMemoryOnly: false,
                    groupContainer: .none,
                    cloudKitDatabase: .none
                )
                let container = try makeContainer(config: localConfig)
                Task { @MainActor in
                    let context = container.mainContext
                    let themeRepo = ThemeRepository(modelContext: context)
                    try? PresetThemes.populatePresetThemes(in: themeRepo)
                }
                return container
            } catch {
                fatalError("Could not open persistent ModelContainer: \(error)")
            }
        }
    }()

    init() {
        #if os(visionOS)
        StillwaterWorld.registerSystems()
        #endif
        NotificationHandler.shared.setModelContext(sharedModelContainer.mainContext)
        // Set up notification delegate
        UNUserNotificationCenter.current().delegate = NotificationHandler.shared

        // Setup notification categories
        Task {
            await NotificationManager.shared.setupNotificationCategories()
        }
    }

    var body: some Scene {
        #if os(visionOS)
        WindowGroup(id: StillwaterSession.windowID, for: StillwaterSession.Home.self) { _ in
            mainContent
        } defaultValue: {
            .intentions
        }
        .defaultSize(width: 1000, height: 660)
        .modelContainer(sharedModelContainer)
        .handlesExternalEvents(matching: StillwaterSession.RoomWindow.home.links)

        WindowGroup(Text("Stillwater", tableName: "Stillwater"), id: StillwaterSession.reminderID,
                    for: StillwaterSession.Reminder.self) { _ in
            StillwaterReminder()
                .modifier(StillwaterRoomLinks(window: .reminder))
                .environment(stillwater)
                .onAppear(perform: startServices)
        } defaultValue: {
            .intention
        }
        .defaultSize(width: 490, height: 310)
        .windowResizability(.contentSize)
        .modelContainer(sharedModelContainer)
        .handlesExternalEvents(matching: StillwaterSession.RoomWindow.reminder.links)

        ImmersiveSpace(id: StillwaterSession.spaceID) {
            StillwaterFocusReader { selection in
                StillwaterImmersion(focus: stillwater.transientFocusText ?? selection.focus?.text)
            }
            .environment(stillwater)
        }
        .modelContainer(sharedModelContainer)
        .immersionStyle(selection: .constant(StillwaterSession.immersion), in: .progressive)
        #else
        WindowGroup {
            mainContent
                #if os(macOS)
                .frame(minWidth: 360, minHeight: 250)
                #endif
        }
        .modelContainer(sharedModelContainer)
        #if os(macOS)
        .defaultSize(width: 940, height: 650)
        .windowResizability(.contentMinSize)
        #endif
        #endif
    }

    private var mainContent: some View {
        ContentView()
            #if os(watchOS)
            .id(onboardingCompletionID)
            #endif
            .environmentObject(AppThemeManager(modelContext: sharedModelContainer.mainContext))
            .environmentObject(BackendHealthManager.shared)
            #if os(visionOS)
            .environment(stillwater)
            #elseif os(watchOS)
            .sheet(isPresented: $showOnboarding) {
                OnboardingContainerView {
                    showOnboarding = false
                    onboardingCompletionID = UUID()
                }
            }
            #endif
            .onAppear {
                #if os(visionOS)
                OnboardingManager.shared.setModelContext(sharedModelContainer.mainContext)
                #elseif os(macOS)
                if Self.testStoreID == nil && !OnboardingManager.shared.hasCompletedOnboarding {
                    OnboardingManager.shared.setModelContext(sharedModelContainer.mainContext)
                    OnboardingManager.shared.completeOnboarding()
                }
                #elseif os(watchOS)
                // Set model context for OnboardingManager
                OnboardingManager.shared.setModelContext(sharedModelContainer.mainContext)

                // Check if user has existing intentions - if so, skip onboarding
                let context = sharedModelContainer.mainContext
                let intentionRepo = IntentionRepository(modelContext: context)
                let existingIntentions = intentionRepo.getAll()
                let hasIntentions = !existingIntentions.isEmpty

                // If user has intentions, automatically complete onboarding
                if hasIntentions && !OnboardingManager.shared.hasCompletedOnboarding {
                    OnboardingManager.shared.completeOnboarding()
                }

                // Only show onboarding if not completed AND no existing intentions
                showOnboarding = !OnboardingManager.shared.hasCompletedOnboarding && !hasIntentions
                #endif

                startServices()
            }
    }

    private func startServices() {
        guard Self.testStoreID == nil else { return }
        #if os(visionOS)
        // Bringing the window back from the garden is part of the same visit.
        guard !didStartSpatialServices else { return }
        didStartSpatialServices = true
        #endif

        // Check backend health on app launch
        Task { @MainActor in
            await BackendHealthManager.shared.checkBackendHealth()
        }

        // Reschedule notifications based on saved preferences
        Task { @MainActor in
            let context = sharedModelContainer.mainContext
            let prefsRepo = UserPreferencesRepository(modelContext: context)
            if let prefs = prefsRepo.getPreferences() {
                let settings = prefs.notificationSettings
                await NotificationManager.shared.scheduleAllNotifications(settings: settings)
            }

            // Sync widget data on app launch
            WidgetDataService.shared.updateWidgetDataFromSwiftData(modelContext: context)

            // Check if auto-generation is needed
            let intentionRepo = IntentionRepository(modelContext: context)
            let profileRepo = UserProfileRepository(modelContext: context)
            let autoService = AutoIntentionService(
                apiClient: .shared,
                intentionRepository: intentionRepo,
                userProfileRepository: profileRepo,
                modelContext: context
            )

            if autoService.shouldGenerateIntentions() {
                // Generate intentions in background (don't block UI)
                Task {
                    do {
                        try await autoService.generateCurrentWeekIntentions()
                        // Reload widget after generating
                        WidgetDataService.shared.updateWidgetDataFromSwiftData(modelContext: context)
                    } catch {
                        // Silently fail - user can manually generate if needed
                        print("Auto-generation failed: \(error.localizedDescription)")
                    }
                }
            }
        }
    }
}

// Wrapper view to inject theme manager
struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var themeManager: AppThemeManager
    #if os(visionOS)
    @Environment(StillwaterSession.self) private var stillwater
    #else
    @State private var pendingURL: URL?
    #endif
    @AppStorage("openNewIntentionFromNotification") private var openNewIntentionFromNotification = false

    var body: some View {
        #if os(watchOS)
        WatchOSIntentionsView()
            .onOpenURL { url in
                handleURL(url)
            }
        #else
        Group {
            #if os(visionOS)
            @Bindable var session = stillwater
            StillwaterHome(pendingURL: $session.pendingHomeURL)
                .modifier(StillwaterRoomLinks(window: .home))
            #elseif os(iOS)
            IntentionLaunchView(pendingURL: $pendingURL)
            #else
            IntentionsListView(pendingURL: $pendingURL)
            #endif
        }
            .onAppear { handleNotificationNavigation() }
            .onChange(of: openNewIntentionFromNotification) { _, _ in handleNotificationNavigation() }
            #if !os(visionOS)
            .onOpenURL { url in handleURL(url) }
            #endif
            #if os(iOS)
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                guard let url = activity.webpageURL else { return }
                handleURL(url)
            }
            #endif
        #endif
    }

    private func handleURL(_ url: URL) {
        #if os(iOS)
        // A public link opens only the existing blank composer. The app never
        // creates an intention, imports text, or accesses a private record here.
        if url.scheme?.lowercased() == "https" {
            guard IntentionLink(url: url) == .new else { return }
            pendingURL = url
            return
        }
        #endif
        guard url.scheme == "dailyintentions" else { return }
        #if os(visionOS)
        stillwater.pendingHomeURL = url
        #else
        pendingURL = url
        #endif
    }

    private func handleNotificationNavigation() {
        guard openNewIntentionFromNotification else { return }
        if let url = URL(string: "dailyintentions://new") { handleURL(url) }
        openNewIntentionFromNotification = false
    }
}
