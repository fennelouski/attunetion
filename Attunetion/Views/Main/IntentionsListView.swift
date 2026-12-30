//
//  IntentionsListView.swift
//  Attunetion
//
//  Created by Nathan Fennel on 12/2/25.
//

import SwiftUI
import SwiftData

struct IntentionsListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @Environment(\.colorScheme) var colorScheme
    @EnvironmentObject var themeManager: AppThemeManager
    @StateObject private var animationSpeedManager = AnimationSpeedManager.shared
    @Query(sort: \Intention.id) private var storedIntentions: [Intention]
    @Binding var pendingURL: URL?
    @State private var viewModel: IntentionsViewModel!
    @State private var creation: IntentionCreation?
    @State private var navigationPath: [UUID] = []
    @State private var showingMissingIntention = false
    @State private var showingGuide = false
    #if !os(watchOS)
    @State private var stillwaterPreview: Intention?
    #endif
    #if os(macOS)
    @State private var showingFocus = false
    @State private var showingCompactLibrary = false
    @State private var focusedIntentionID: UUID?
    @State private var showingFocusChooser = false
    #endif
    #if DEBUG && targetEnvironment(simulator)
    @State private var openedTestScene = false
    #endif
    @State private var isSearchBarVisible = false
    @AppStorage("intentionListStyle") private var intentionListStyle: IntentionListStyle = .cards

    private enum IntentionCreation: String, Identifiable {
        case manual
        #if os(macOS)
        case personalized
        #endif

        var id: String { rawValue }
    }
    
    init(pendingURL: Binding<URL?> = .constant(nil)) {
        self._pendingURL = pendingURL
    }
    
    private var verticalPadding: CGFloat {
        #if os(iOS)
        return 16
        #else
        return 20
        #endif
    }
    
    private var horizontalPadding: CGFloat {
        #if os(watchOS)
        return 8
        #elseif os(iOS)
        return 20
        #else
        return 24
        #endif
    }
    
    private var topPadding: CGFloat {
        #if os(watchOS)
        return 8
        #elseif os(iOS)
        return 12
        #else
        return 16
        #endif
    }
    
    private var verticalScopePadding: CGFloat {
        #if os(watchOS)
        return 6
        #elseif os(iOS)
        return 10
        #else
        return 12
        #endif
    }
    
    private var vStackSpacing: CGFloat {
        #if os(watchOS)
        return 12
        #elseif os(iOS)
        return 16
        #else
        return 20
        #endif
    }
    
    private var cardHorizontalPadding: CGFloat {
        #if os(watchOS)
        return 8
        #elseif os(iOS)
        return 20
        #else
        return 24
        #endif
    }
    
    // Empty state spacing and sizing
    private var emptyStateVStackSpacing: CGFloat {
        #if os(watchOS)
        return 16
        #else
        return 24
        #endif
    }
    
    private var guideTopPadding: CGFloat { 8 }

    /// Check if search button should be shown (requires at least 3 intentions)
    private var shouldShowSearchButton: Bool {
        storedIntentions.count >= 3
    }
    
    var body: some View {
        #if os(macOS)
        GeometryReader { geometry in
            let isCompact = geometry.size.width < 540 || geometry.size.height < 350
            navigation(isCompact: isCompact)
                .onChange(of: isCompact) { _, compact in
                    if !compact { showingCompactLibrary = false }
                }
        }
        #else
        navigation(isCompact: false)
        #endif
    }

    private func navigation(isCompact: Bool) -> some View {
        #if os(macOS)
        let showsFocus = showingFocus || (isCompact && !showingCompactLibrary)
        #endif
        return Group {
            if viewModel != nil {
                NavigationStack(path: $navigationPath) {
                    ZStack {
                        // Custom background
                        AppBackground(themeManager: themeManager)
                            .ignoresSafeArea()
                        
                        #if os(macOS)
                        if showsFocus {
                            MacIntentionFocusView(
                                intention: storedIntentions.first { $0.id == focusedIntentionID } ?? viewModel.currentIntention,
                                hasIntentions: !storedIntentions.isEmpty,
                                isCompact: isCompact,
                                openLibrary: { openLibrary(isCompact: isCompact) },
                                createIntention: { creation = .manual },
                                chooseIntention: { showingFocusChooser = true },
                                suggestIntention: presentSuggestions
                            )
                        } else {
                            library
                        }
                        #else
                        library
                        #endif
                    }
                    .navigationTitle(String(localized: "Attunetion"))
                    #if os(iOS)
                    .navigationBarTitleDisplayMode(.large)
                    #endif
                    .navigationDestination(for: UUID.self) { id in
                        if let intention = viewModel.intention(byID: id) {
                            IntentionDetailView(intention: intention, viewModel: viewModel)
                        }
                    }
                    .toolbar {
                        if shouldShowSearchButton {
                            ToolbarItem(placement: .automatic) {
                                Button("Search Intentions", systemImage: "magnifyingglass") {
                                    #if os(macOS)
                                    if showsFocus {
                                        openLibrary(isCompact: isCompact)
                                        isSearchBarVisible = true
                                        return
                                    }
                                    #endif
                                    animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                                        isSearchBarVisible.toggle()
                                        if !isSearchBarVisible { viewModel.searchQuery = "" }
                                    }
                                }
                                .labelStyle(.iconOnly)
                                .accessibilityIdentifier("intention-search")
                            }
                        }

                        #if os(macOS)
                        if !showsFocus {
                            ToolbarItem(placement: .automatic) {
                                Button("Generate Personalized Intentions", systemImage: "sparkles", action: presentSuggestions)
                                    .labelStyle(.iconOnly)
                                    .help(Text("Generate Personalized Intentions"))
                                    .accessibilityIdentifier("personalized-intentions")
                            }

                            ToolbarItem(placement: .automatic) {
                                Button {
                                    showFocus()
                                } label: {
                                    Label {
                                        Text("Focus View", tableName: "Stillwater")
                                    } icon: {
                                        Image(systemName: "moon.stars")
                                    }
                                }
                                .labelStyle(.iconOnly)
                                .help(Text("Focus View", tableName: "Stillwater"))
                                .accessibilityIdentifier("mac-intention-focus")
                            }
                        }
                        #endif

                        ToolbarItem(placement: .primaryAction) {
                            Button("New Intention", systemImage: "plus") {
                                #if os(iOS)
                                HapticFeedback.medium()
                                #endif
                                creation = .manual
                            }
                            .labelStyle(.iconOnly)
                            .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                            .accessibilityIdentifier("new-intention")
                        }

                        ToolbarItem(placement: .automatic) {
                            NavigationLink(destination: SettingsView()) {
                                Label("Settings", systemImage: "gearshape")
                            }
                            .labelStyle(.iconOnly)
                        }
                    }
                    .sheet(item: $creation) { route in
                        #if os(macOS)
                        MacIntentionCreationView(viewModel: viewModel, startsWithSuggestions: route == .personalized)
                        #else
                        NewIntentionView(viewModel: viewModel)
                        #endif
                    }
                    .sheet(isPresented: $showingGuide) {
                        IntentionGuideView(modelContext: modelContext)
                    }
                    #if os(macOS)
                    .sheet(isPresented: $showingFocusChooser) {
                        StillwaterChooser(
                            intentions: storedIntentions.sorted { $0.date > $1.date },
                            selectedID: focusedIntentionID
                        ) { choice in
                            showFocus(for: choice)
                            showingFocusChooser = false
                        }
                        .frame(minWidth: 360, idealWidth: 510, minHeight: 320, idealHeight: 500)
                    }
                    #endif
                    #if os(iOS)
                    .fullScreenCover(item: $stillwaterPreview) { IntentionStillwaterRoom(intention: $0) }
                    #elseif os(macOS) || os(visionOS)
                    .sheet(item: $stillwaterPreview) { IntentionStillwaterRoom(intention: $0) }
                    #endif
                    .onChange(of: showingGuide) { oldValue, newValue in
                        // Reload intentions when guide dismisses (user may have created intentions)
                        if oldValue == true && newValue == false {
                            viewModel?.loadIntentions()
                        }
                    }
                    .onChange(of: shouldShowSearchButton) { _, canSearch in
                        // Hide search bar if intentions drop below 3
                        if !canSearch && isSearchBarVisible {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                isSearchBarVisible = false
                                viewModel.searchQuery = ""
                            }
                        }
                    }
                    .alert("Intention Unavailable", isPresented: $showingMissingIntention) {
                        Button("OK", role: .cancel) {}
                    } message: {
                        Text("This intention may have been deleted. Open another intention or create a new one.")
                    }
                    .onChange(of: pendingURL) { _, _ in handlePendingURL() }
                    .onAppear {
                        handlePendingURL()
                        #if DEBUG && targetEnvironment(simulator)
                        openTestScene()
                        #endif
                    }
                }
            } else {
                ZStack {
                    AppBackground(themeManager: themeManager)
                    ProgressView()
                        .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                }
                .onAppear {
                    viewModel = IntentionsViewModel(modelContext: modelContext)
                }
            }
        }
        .onChange(of: storedIntentions.map(\.id)) { _, ids in
            // Search and scope changes can hide a row without deleting it.
            navigationPath.removeAll { !ids.contains($0) }
        }
        .onChange(of: storedIntentions.map(\.updatedAt)) {
            viewModel?.loadIntentions()
            WidgetDataService.shared.updateWidgetDataFromSwiftData(modelContext: modelContext)
        }
        #if os(macOS)
        .onChange(of: storedIntentions.map(\.id)) { previous, current in
            if let id = focusedIntentionID, previous.contains(id), !current.contains(id) {
                focusedIntentionID = nil
            }
        }
        #endif
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { viewModel?.loadIntentions() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            viewModel?.loadIntentions()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            viewModel?.loadIntentions()
        }
        .onAppear {
            if viewModel == nil {
                viewModel = IntentionsViewModel(modelContext: modelContext)
            }
        }
    }

    #if os(macOS)
    private func openLibrary(isCompact: Bool) {
        showingFocus = false
        showingCompactLibrary = isCompact
    }

    private func presentSuggestions() {
        creation = .personalized
    }

    private func showFocus(for id: UUID? = nil) {
        focusedIntentionID = id
        showingFocus = true
    }

    private func focusAction(for intention: Intention) -> some View {
        Button {
            showFocus(for: intention.id)
        } label: {
            Text("Focus View", tableName: "Stillwater")
        }
    }
    #endif

    private var library: some View {
        GeometryReader { geometry in
            let fold = verticalFold(in: geometry)
            let margins = foldMargins(for: fold, width: geometry.size.width)
            VStack(spacing: 0) {
                controls
                    .padding(.leading, margins.leading)
                    .padding(.trailing, margins.trailing)

                if storedIntentions.isEmpty {
                    emptyLibrary
                        .padding(.leading, margins.leading)
                        .padding(.trailing, margins.trailing)
                } else if viewModel.filteredIntentions.isEmpty {
                    ContentUnavailableView.search(text: viewModel.searchQuery)
                        .padding(.leading, margins.leading)
                        .padding(.trailing, margins.trailing)
                } else {
                    intentionFeed
                }
            }
        }
        #if os(macOS)
        .frame(maxWidth: 1080)
        #else
        .frame(maxWidth: 960)
        #endif
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var controls: some View {
        VStack(spacing: 0) {
            if isSearchBarVisible {
                SearchBar(text: Binding(
                    get: { viewModel.searchQuery },
                    set: { viewModel.searchQuery = $0 }
                ), themeManager: themeManager)
                .padding(.horizontal, horizontalPadding)
                .padding(.top, topPadding)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if let availableScopes = viewModel.availableScopes {
                ScrollView(.horizontal, showsIndicators: false) {
                    ScopeSelector(
                        selectedScope: Binding(
                            get: { viewModel.selectedScope },
                            set: { viewModel.selectedScope = $0 }
                        ),
                        themeManager: themeManager,
                        availableScopes: availableScopes
                    )
                    .padding(.horizontal, 24)
                }
                .padding(.vertical, verticalScopePadding)
            }
        }
    }

    private var emptyLibrary: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: emptyStateVStackSpacing) {
                    Image(decorative: "StillwaterHorizon")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 200, height: 200)
                        .clipShape(Circle())

                    Text("Set your first intention")
                        .font(.system(.title, design: .serif, weight: .medium))
                        .foregroundStyle(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: guideTopPadding) {
                        PrimaryButton("Create Intention", themeManager: themeManager) {
                            creation = .manual
                        }
                        #if os(macOS)
                        Button("Generate Personalized Intentions", systemImage: "sparkles", action: presentSuggestions)
                            .buttonStyle(.bordered)
                        #endif
                        TextButton("How to create good intentions", themeManager: themeManager) {
                            showingGuide = true
                        }
                    }
                    .frame(maxWidth: 360)
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .frame(maxWidth: 460)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var intentionFeed: some View {
        GeometryReader { geometry in
            let division = verticalFold(in: geometry)
            let sectionWidth = geometry.size.width
            let foldPadding = foldMargins(for: division, width: sectionWidth)
            let columns = feedColumns(width: sectionWidth, fold: division)

            FadedScrollView(themeManager: themeManager) {
                let layout = columns.map { AnyLayout(IntentionFeedColumns(leading: $0.leading, gap: $0.gap, spacing: vStackSpacing)) }
                    ?? AnyLayout(VStackLayout(spacing: vStackSpacing))
                layout {
                    if let current = featuredIntention {
                        #if os(iOS) || os(macOS) || os(visionOS)
                        StillwaterHomeFeature(intention: current, theme: viewModel.getTheme(for: current),
                                              isCurrent: viewModel.currentIntention?.id == current.id) {
                            stillwaterPreview = current
                        }
                        #if os(macOS)
                        .contextMenu { focusAction(for: current) }
                        #endif
                        #else
                        NavigationLink(value: current.id) {
                            IntentionCard(text: current.text, scope: current.scope, date: current.date,
                                          theme: viewModel.getTheme(for: current), font: current.customFont,
                                          quote: current.quote, suggested: current.aiGenerated, isLink: true)
                        }
                        .buttonStyle(.plain)
                        #endif
                    } else {
                        Color.clear.frame(height: 0).accessibilityHidden(true)
                    }

                    history

                    Button {
                        showingGuide = true
                    } label: {
                        Label("Need inspiration?", systemImage: "lightbulb")
                            .font(.subheadline.weight(.medium))
                            .multilineTextAlignment(.leading)
                            .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                            .padding(14)
                            .frame(maxWidth: .infinity)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, verticalPadding)
                .padding(.leading, cardHorizontalPadding + (columns == nil ? foldPadding.leading : 0))
                .padding(.trailing, cardHorizontalPadding + (columns == nil ? foldPadding.trailing : 0))
            }
            #if os(iOS)
            .refreshable {
                themeManager.loadThemePreference()
                viewModel.loadIntentions()
            }
            #endif
        }
    }

    private var featuredIntention: Intention? {
        let items = viewModel.filteredIntentions
        if let active = viewModel.currentIntention, items.contains(where: { $0.id == active.id }) {
            return active
        }
        #if os(watchOS)
        return nil
        #else
        guard viewModel.searchQuery.isEmpty else { return nil }
        return items.filter { $0.date <= .now }.max(by: { $0.date < $1.date })
            ?? items.min(by: { $0.date < $1.date })
        #endif
    }

    @ViewBuilder
    private var history: some View {
        let featuredID = featuredIntention?.id
        let intentions = viewModel.pastAndFutureIntentions.filter { $0.id != featuredID }
        if intentions.isEmpty {
            Color.clear.frame(height: 0).accessibilityHidden(true)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                let header = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading))
                    : AnyLayout(HStackLayout(spacing: 8))
                header {
                    Text("Intentions")
                        .font(.system(.title2, design: .serif, weight: .medium))
                        .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                        .accessibilityAddTraits(.isHeader)
                    if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                    #if os(watchOS)
                    sortPicker
                    #else
                    Menu {
                        sortPicker
                    } label: {
                        Label("Sort", systemImage: "arrow.up.arrow.down")
                            .font(.subheadline.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .fixedSize()
                    .accessibilityIdentifier("intention-sort")
                    .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                    #endif
                }

                VStack(spacing: intentionListStyle == .separators ? 0 : vStackSpacing) {
                    ForEach(intentions) { intention in
                        VStack(spacing: 0) {
                            NavigationLink(value: intention.id) {
                                intentionRow(for: intention)
                            }
                            .buttonStyle(.plain)
                            #if os(macOS)
                            .contextMenu { focusAction(for: intention) }
                            #endif

                            if intentionListStyle == .separators && intention.id != intentions.last?.id {
                                Divider().padding(.leading, 16)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var sortPicker: some View {
        Picker("Sort", selection: Binding(
            get: { viewModel.sortOrder },
            set: { viewModel.sortOrder = $0 }
        )) {
            ForEach(SortOrder.allCases, id: \.self) { order in
                Text(order.localizedName).tag(order)
            }
        }
    }

    private func verticalFold(in geometry: GeometryProxy) -> CGRect? {
        #if os(iOS)
        if #available(iOS 27.1, *) {
            return geometry.reservedRegions(kind: .division)
                .first { $0.isActive && $0.frame.height > $0.frame.width }?.frame
        }
        #endif
        return nil
    }

    private func feedColumns(width: CGFloat, fold: CGRect?) -> (leading: CGFloat, gap: CGFloat)? {
        #if os(iOS) || os(macOS)
        #if os(macOS)
        guard width >= 780 else { return nil }
        #else
        guard horizontalSizeClass == .regular else { return nil }
        #endif
        guard !dynamicTypeSize.isAccessibilitySize,
              let current = featuredIntention,
              viewModel.pastAndFutureIntentions.contains(where: { $0.id != current.id }) else { return nil }
        let inset = cardHorizontalPadding
        let minimum = CGFloat(248)
        if let fold {
            let leading = fold.minX - 8 - inset
            let trailing = width - fold.maxX - 8 - inset
            guard min(leading, trailing) >= minimum else { return nil }
            return (leading, fold.width + 16)
        }
        let gap = CGFloat(24)
        let usable = width - 2 * inset - gap
        guard usable >= minimum * 2 else { return nil }
        return (max(minimum, usable * 0.45), gap)
        #else
        return nil
        #endif
    }

    private func foldMargins(for fold: CGRect?, width: CGFloat) -> (leading: CGFloat, trailing: CGFloat) {
        guard let fold, fold.minX > 0, fold.maxX < width else { return (0, 0) }
        let leading = fold.minX - 8
        let trailing = width - fold.maxX - 8
        return leading > trailing ? (0, width - leading) : (width - trailing, 0)
    }

    private func intentionRow(for intention: Intention) -> IntentionRowView {
        IntentionRowView(
            intention: intention,
            themeManager: themeManager,
            style: intentionListStyle,
            intentionTheme: viewModel.getTheme(for: intention)
        )
    }

    private func handlePendingURL() {
        guard let url = pendingURL, let viewModel else { return }
        pendingURL = nil
        switch IntentionLink(url: url) {
        case .new:
            creation = .manual
        case .existing(let id):
            if viewModel.intention(byID: id) != nil {
                creation = nil
                navigationPath = [id]
            } else {
                showingMissingIntention = true
            }
        case nil:
            break
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    private func openTestScene() {
        let variables = ProcessInfo.processInfo.environment
        guard !openedTestScene, variables["ATTUNETION_TEST_LIBRARY"] == "store" else { return }
        openedTestScene = true
        switch variables["ATTUNETION_TEST_SCENE"] {
        case "detail":
            if let id = viewModel.currentIntention?.id { navigationPath = [id] }
        case "guide": showingGuide = true
        default: break
        }
    }
    #endif
}

/// Shared by the feed, detail screen and live editor preview.
struct IntentionCard: View {
    let text: String
    let scope: IntentionScope
    let date: Date
    let theme: IntentionTheme?
    let font: String?
    var quote: String?
    var suggested = false
    var isLink = false
    var isPreview = false
    var featuredLabel: String?
    var openFocus: (() -> Void)?
    var editSchedule: (() -> Void)?
    var readQuote: ((String) -> Void)?

    @Environment(\.dynamicTypeSize) private var typeSize
    private let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)

    private var ink: Color {
        if let theme, !theme.hasBackgroundImage { return theme.textColorValue }
        return .white
    }

    private var title: String {
        scope.isCurrent(date) ? scope.currentTitle : scope.displayName
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                let period = Label(featuredLabel ?? title, systemImage: scope.stillwaterSymbol)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if let editSchedule {
                    Button(action: editSchedule) { period.frame(minHeight: 44) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Edit intention schedule")
                } else {
                    period
                }
                Spacer(minLength: 0)
                if suggested {
                    Image(systemName: "sparkles").accessibilityLabel("Suggested")
                }
            }
            .padding(.trailing, isLink ? 44 : 0)
            Spacer(minLength: isPreview ? 14 : 54)
            let heading = Text(text)
                .font(.system(isPreview ? .title2 : .largeTitle,
                              design: FontOption.option(for: font)?.design ?? .serif, weight: .medium))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let openFocus {
                Button(action: openFocus) {
                    VStack(alignment: .leading, spacing: 10) {
                        heading
                        Label("Focus in Stillwater", systemImage: "water.waves").font(.footnote.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(.rect)
                }
                #if os(watchOS)
                .buttonStyle(.plain)
                #else
                .buttonStyle(StillwaterPressStyle())
                #endif
                .accessibilityIdentifier("intention-enter-focus")
            } else {
                heading
            }
            let dateLabel = Text(date, format: .dateTime.month(.wide).day().year()).font(.subheadline)
            if let editSchedule {
                Button(action: editSchedule) {
                    Label { dateLabel } icon: { Image(systemName: "calendar") }
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Edit intention date")
            } else {
                HStack {
                    dateLabel
                    if isLink {
                        Spacer()
                        Image(systemName: "chevron.forward").font(.footnote.bold()).accessibilityHidden(true)
                    }
                }
            }
            if let quote, !quote.isEmpty {
                Divider().overlay(ink.opacity(0.4))
                let quoteLabel = Text(quote).italic().fixedSize(horizontal: false, vertical: true)
                if let readQuote {
                    Button { readQuote(quote) } label: {
                        quoteLabel.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Read the quote")
                } else {
                    quoteLabel
                }
            }
            if !isLink, !isPreview, let theme, theme.hasBackgroundImage,
               let credit = theme.attributionText, !credit.isEmpty {
                Group {
                    if let rawURL = theme.attributionURL, let url = URL(string: rawURL) {
                        Link(credit, destination: url).tint(.white)
                    } else {
                        Text(credit)
                    }
                }
                .font(.footnote)
            }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(ink)
        .padding(isPreview || typeSize.isAccessibilitySize ? 18 : 24)
        .frame(maxWidth: .infinity, minHeight: isPreview ? 156 : (isLink ? 252 : 320), alignment: .leading)
        .background { backdrop }
        .clipShape(shape)
        .overlay(shape.strokeBorder(ink.opacity(0.12)))
        .contentShape(shape)
    }

    @ViewBuilder private var backdrop: some View {
        if let theme, !theme.hasBackgroundImage {
            CurrentIntentionGradient(shape: shape, colors: [theme.backgroundColorValue, theme.accentColorValue])
                .overlay(theme.backgroundColorValue.opacity(0.72))
        } else {
            ZStack {
                StillwaterInk.shore
                if let theme, let source = theme.backgroundImageURL, let url = URL(string: source) {
                    GeometryReader { geometry in
                        AsyncImage(url: url) { result in
                            switch result {
                            case .success(let image):
                                image.resizable().scaledToFill()
                            case .empty:
                                ProgressView().tint(.white).accessibilityHidden(true)
                            default:
                                LinearGradient(colors: [theme.backgroundColorValue, theme.accentColorValue],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)
                            }
                        }
                        .frame(width: geometry.size.width, height: geometry.size.height)
                    }
                    Color.black.opacity(0.52)
                } else {
                    StillwaterArtwork()
                    LinearGradient(stops: [
                        .init(color: .black.opacity(0.56), location: 0),
                        .init(color: .clear, location: 0.27),
                        .init(color: StillwaterInk.shore.opacity(0.72), location: 0.60),
                        .init(color: StillwaterInk.shore.opacity(0.94), location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
            }
        }
    }
}

private struct CurrentIntentionGradient: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    let shape: RoundedRectangle
    let colors: [Color]

    var body: some View {
        if reduceMotion || scenePhase != .active {
            fill(offset: 0)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { timeline in
                let seconds = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 24)
                fill(offset: 0.075 * sin(seconds * 2 * .pi / 24))
            }
        }
    }

    private func fill(offset: CGFloat) -> some View {
        shape.fill(LinearGradient(
            colors: colors,
            startPoint: UnitPoint(x: offset, y: 0),
            endPoint: UnitPoint(x: 1 + offset, y: 1)
        ))
    }
}

private struct IntentionFeedColumns: Layout {
    let leading: CGFloat
    let gap: CGFloat
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? leading * 2 + gap
        let trailing = max(0, width - leading - gap)
        let firstColumn = ProposedViewSize(width: leading, height: nil)
        let secondColumn = ProposedViewSize(width: trailing, height: nil)
        let focusHeight = subviews[0].sizeThatFits(firstColumn).height
        let historyHeight = subviews[1].sizeThatFits(secondColumn).height
        let guideHeight = subviews[2].sizeThatFits(firstColumn).height
        return CGSize(width: width, height: max(focusHeight + spacing + guideHeight, historyHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let firstColumn = ProposedViewSize(width: leading, height: nil)
        let secondColumn = ProposedViewSize(width: max(0, bounds.width - leading - gap), height: nil)
        let focusHeight = subviews[0].sizeThatFits(firstColumn).height
        subviews[0].place(at: bounds.origin, anchor: .topLeading, proposal: firstColumn)
        subviews[1].place(at: CGPoint(x: bounds.minX + leading + gap, y: bounds.minY),
                          anchor: .topLeading, proposal: secondColumn)
        subviews[2].place(at: CGPoint(x: bounds.minX, y: bounds.minY + focusHeight + spacing),
                          anchor: .topLeading, proposal: firstColumn)
    }
}

#Preview {
    let container = try! ModelContainer(for: Intention.self, IntentionTheme.self, UserPreferences.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    IntentionsListView()
        .modelContainer(container)
        .environmentObject(AppThemeManager())
}

// Shared route parsing for widget links; malformed links leave navigation unchanged.
enum IntentionLink: Equatable {
    case new
    case existing(UUID)

    init?(url: URL) {
        guard url.scheme == "dailyintentions", url.user == nil, url.password == nil,
              url.port == nil, url.query == nil, url.fragment == nil else { return nil }
        switch url.host {
        case "new" where url.path.isEmpty || url.path == "/": self = .new
        case "intention":
            let parts = url.path.split(separator: "/")
            guard parts.count == 1, let id = UUID(uuidString: String(parts[0])) else { return nil }
            self = .existing(id)
        default: return nil
        }
    }
}
