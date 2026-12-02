//
//  IntentionsListView.swift
//  Attunetion
//
//  Created by Nathan Fennel on 12/2/25.
//

import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#endif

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
    @State private var showingNewIntention = false
    @State private var navigationPath: [UUID] = []
    @State private var showingMissingIntention = false
    @State private var showingGuide = false
    #if DEBUG && targetEnvironment(simulator)
    @State private var openedTestScene = false
    #endif
    @State private var isSearchBarVisible = false
    @AppStorage("intentionListStyle") private var intentionListStyle: IntentionListStyle = .cards
    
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
    
    private var emptyStateIconSize: CGFloat {
        #if os(watchOS)
        return 40
        #else
        return 64
        #endif
    }
    
    private var emptyStateInnerVStackSpacing: CGFloat {
        #if os(watchOS)
        return 8
        #else
        return 12
        #endif
    }
    
    private var guideTopPadding: CGFloat { 8 }

    /// Check if search button should be shown (requires at least 3 intentions)
    private var shouldShowSearchButton: Bool {
        storedIntentions.count >= 3
    }
    
    var body: some View {
        Group {
            if viewModel != nil {
                NavigationStack(path: $navigationPath) {
                    ZStack {
                        // Custom background
                        AppBackground(themeManager: themeManager)
                            .ignoresSafeArea()
                        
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
                        .frame(maxWidth: 960)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                                    animationSpeedManager.withSpringAnimation(response: 0.3, dampingFraction: 0.8) {
                                        isSearchBarVisible.toggle()
                                        if !isSearchBarVisible { viewModel.searchQuery = "" }
                                    }
                                }
                                .labelStyle(.iconOnly)
                                .accessibilityIdentifier("intention-search")
                            }
                        }

                        ToolbarItem(placement: .primaryAction) {
                            Button("New Intention", systemImage: "plus") {
                                #if os(iOS)
                                HapticFeedback.medium()
                                #endif
                                showingNewIntention = true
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
                    .sheet(isPresented: $showingNewIntention) {
                        NewIntentionView(viewModel: viewModel)
                    }
                    .sheet(isPresented: $showingGuide) {
                        IntentionGuideView(modelContext: modelContext)
                    }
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
        .onChange(of: storedIntentions.map(\.updatedAt)) {
            viewModel?.loadIntentions()
            WidgetDataService.shared.updateWidgetDataFromSwiftData(modelContext: modelContext)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { viewModel?.loadIntentions() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            viewModel?.loadIntentions()
        }
        .onAppear {
            if viewModel == nil {
                viewModel = IntentionsViewModel(modelContext: modelContext)
            }
        }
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
                    AnimatedSparklesIcon(
                        size: emptyStateIconSize,
                        color: themeManager.accentColor(for: colorScheme).toSwiftUIColor()
                    )
                    .accessibilityHidden(true)

                    VStack(spacing: emptyStateInnerVStackSpacing) {
                        Text("Set your first intention")
                            .font(.title.weight(.light))
                            .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                        Text("Create a daily, weekly, or monthly intention to get started")
                            .font(.body)
                            .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                    VStack(spacing: guideTopPadding) {
                        PrimaryButton("Create Intention", themeManager: themeManager) {
                            showingNewIntention = true
                        }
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
                    if let current = viewModel.currentIntention,
                       viewModel.filteredIntentions.contains(where: { $0.id == current.id }) {
                        NavigationLink(value: current.id) {
                            CurrentIntentionCard(intention: current, viewModel: viewModel, themeManager: themeManager)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear.frame(height: 0).accessibilityHidden(true)
                    }

                    history

                    Button {
                        showingGuide = true
                    } label: {
                        Label("Need help? Learn how to create great intentions", systemImage: "lightbulb.fill")
                            .font(.subheadline.weight(.medium))
                            .multilineTextAlignment(.leading)
                            .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                            .padding(14)
                            .frame(maxWidth: .infinity)
                            .background(themeManager.accentColor(for: colorScheme).toSwiftUIColor().opacity(0.10),
                                        in: RoundedRectangle(cornerRadius: 12))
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

    @ViewBuilder
    private var history: some View {
        let intentions = viewModel.pastAndFutureIntentions
        if intentions.isEmpty {
            Color.clear.frame(height: 0).accessibilityHidden(true)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("All Intentions")
                        .font(.title3.weight(.light))
                        .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Picker("Sort", selection: Binding(
                        get: { viewModel.sortOrder },
                        set: { viewModel.sortOrder = $0 }
                    )) {
                        ForEach(SortOrder.allCases, id: \.self) { order in
                            Text(order.localizedName).tag(order)
                        }
                    }
                    #if !os(watchOS)
                    .pickerStyle(.menu)
                    #endif
                }

                VStack(spacing: intentionListStyle == .separators ? 0 : vStackSpacing) {
                    ForEach(intentions) { intention in
                        VStack(spacing: 0) {
                            NavigationLink(value: intention.id) {
                                intentionRow(for: intention)
                            }
                            .buttonStyle(.plain)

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
        #if os(iOS)
        guard horizontalSizeClass == .regular, !dynamicTypeSize.isAccessibilitySize,
              let current = viewModel.currentIntention,
              viewModel.filteredIntentions.contains(where: { $0.id == current.id }),
              !viewModel.pastAndFutureIntentions.isEmpty else { return nil }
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
            showingNewIntention = true
        case .existing(let id):
            if viewModel.intention(byID: id) != nil {
                showingNewIntention = false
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

struct CurrentIntentionCard: View {
    @Environment(\.colorScheme) var colorScheme
    @ScaledMetric(relativeTo: .title2) private var intentionTextSize = 28.0
    let intention: Intention
    let viewModel: IntentionsViewModel
    @ObservedObject var themeManager: AppThemeManager
    
    private var theme: IntentionTheme? {
        viewModel.getTheme(for: intention)
    }
    
    private var scopeColor: Color {
        switch intention.scope {
        case .day: return themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        case .week: return themeManager.accentColor(for: colorScheme).toSwiftUIColor().opacity(0.8)
        case .month: return themeManager.accentColor(for: colorScheme).toSwiftUIColor().opacity(0.6)
        case .season: return themeManager.accentColor(for: colorScheme).toSwiftUIColor().opacity(0.7)
        case .year: return themeManager.accentColor(for: colorScheme).toSwiftUIColor().opacity(0.65)
        }
    }
    
    private var dateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        return formatter.string(from: intention.date)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(String(localized: "Current"))
                    .font(.system(size: 12, weight: .semibold, design: .default))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(scopeColor)
                    )
                
                Spacer()
                
                if intention.aiGenerated {
                    HStack(spacing: 4) {
                        Image(systemName: "target")
                        Text(String(localized: "AI"))
                    }
                    .font(.caption2.weight(.medium))
                    .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(themeManager.accentColor(for: colorScheme).toSwiftUIColor().opacity(0.15))
                    )
                }
            }
            
            Text(intention.text)
                .font(.system(size: intentionTextSize, weight: .light, design: FontOption.option(for: intention.customFont)?.design ?? .default))
                .foregroundColor(theme?.textColorValue ?? themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                .lineSpacing(4)
            
            Text("\(intention.scope.displayName) • \(dateString)")
                .font(.subheadline)
                .foregroundColor(theme?.textColorValue.opacity(0.8) ?? themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
            
            if let quote = intention.quote {
                Divider()
                    .background(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor().opacity(0.2))
                
                Text(quote)
                    .font(.body.weight(.light))
                    .italic()
                    .foregroundColor(theme?.textColorValue.opacity(0.9) ?? themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                    .lineSpacing(4)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            Group {
                if let theme {
                    CurrentIntentionGradient(
                        shape: shape,
                        colors: [theme.backgroundColorValue, theme.accentColorValue]
                    )
                } else {
                    shape.fill(
                        colorScheme == .dark
                            ? themeManager.currentTheme.darkSecondaryButtonBackground.toSwiftUIColor().opacity(0.4)
                            : Color.white.opacity(0.6)
                    )
                    .overlay {
                        shape.strokeBorder(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor().opacity(0.1))
                    }
                }
            }
            .shadow(color: .black.opacity(0.07), radius: 8, y: 3)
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
