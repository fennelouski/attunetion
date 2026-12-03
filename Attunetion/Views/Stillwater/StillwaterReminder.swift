#if os(visionOS)
import SwiftData
import SwiftUI

/// The home, floating window and immersive space follow the same record through edits
/// and day changes. The render loop in the garden never needs to fetch SwiftData.
struct StillwaterFocusReader<Content: View>: View {
    @Query(sort: [
        SortDescriptor(\Intention.date, order: .reverse),
        SortDescriptor(\Intention.createdAt, order: .reverse)
    ]) private var intentions: [Intention]
    @Environment(StillwaterSession.self) private var session
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
    @State private var date = Date()
    @ViewBuilder let content: (StillwaterSelection) -> Content

    private struct Revision: Equatable {
        let id: UUID
        let updatedAt: Date
    }

    private struct WidgetInput: Equatable {
        let explicitID: UUID?
        let day: Date
        let records: [Revision]
    }

    var body: some View {
        let selectedID = session.selectedIntentionID
        let selection = StillwaterSelection(intentions: intentions, selectedID: selectedID, at: date, calendar: calendar)
        let input = WidgetInput(explicitID: selectedID, day: calendar.startOfDay(for: date),
                                records: intentions.map { Revision(id: $0.id, updatedAt: $0.updatedAt) })
        content(selection)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { date = Date() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                date = Date()
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
                date = Date()
            }
            .onChange(of: input, initial: true) { previous, next in
                // A cold launch can precede the first CloudKit import. Clear a choice
                // after observing its deletion, rather than while awaiting its arrival.
                if let id = next.explicitID, previous.records.contains(where: { $0.id == id }),
                   !next.records.contains(where: { $0.id == id }) {
                    session.selectedIntentionID = nil
                }
                WidgetDataService.shared.updateWidgetDataFromSwiftData(modelContext: modelContext)
            }
    }
}

struct StillwaterSelection {
    let intentions: [Intention]
    let currentIntentions: [Intention]
    let explicitID: UUID?
    let focus: Intention?
    let date: Date

    init(intentions: [Intention], selectedID: UUID?, at date: Date, calendar: Calendar) {
        self.intentions = intentions
        self.date = date
        // Query order breaks ties within a scope by most recent date and then creation.
        let current = IntentionScope.allCases.compactMap { scope in
            intentions.first { $0.scope == scope && scope.isCurrent($0.date, at: date, calendar: calendar) }
        }
        self.currentIntentions = current
        let selected = selectedID.flatMap { id in intentions.first { $0.id == id } }
        self.explicitID = selected?.id
        self.focus = selected ?? current.first
    }
}

struct StillwaterReminder: View {
    @Environment(StillwaterSession.self) private var session
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @ScaledMetric(relativeTo: .title) private var intentionSize: CGFloat = 38
    @State private var showingWidgetHelp = false

    var body: some View {
        @Bindable var session = session
        StillwaterFocusReader { selection in
            VStack(alignment: .leading, spacing: 0) {
                GeometryReader { geometry in
                    // Short intentions rest in the middle. A long thought, or larger
                    // text, can scroll in full while both navigation actions stay put.
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            eyebrow(selection.focus, day: selection.date)
                            intentionText(selection)
                                .font(.system(size: intentionSize, weight: .regular,
                                              design: FontOption.option(for: selection.focus?.customFont)?.design ?? .serif))
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("stillwater-reminder-focus")
                        }
                        .padding(.horizontal, 30)
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .leading)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }

                controls(hasFocus: selection.focus != nil)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
            }
            .foregroundStyle(StillwaterInk.paper)
            .background {
                StillwaterLandscapeBackdrop()
                    .overlay(StillwaterInk.shore.opacity(0.56))
                    .accessibilityHidden(true)
            }
        }
        .frame(minWidth: 320, minHeight: 225)
        .alert(String(localized: "The garden couldn’t open. Try again.", table: "Stillwater"), isPresented: $session.openFailed) {
            Button("OK", role: .cancel) {}
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stillwater-reminder")
    }

    private func eyebrow(_ intention: Intention?, day: Date) -> some View {
        HStack(spacing: 6) {
            if let intention {
                Image(systemName: intention.scope.stillwaterSymbol)
                    .accessibilityHidden(true)
                Text(verbatim: intention.scope.displayName)
                Circle().frame(width: 3, height: 3).accessibilityHidden(true)
            }
            Text(intention?.date ?? day, format: .dateTime.month(.wide).day().year())
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(StillwaterInk.gold)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func intentionText(_ selection: StillwaterSelection) -> some View {
        if let focus = selection.focus {
            Text(verbatim: focus.text)
        } else if selection.intentions.isEmpty {
            Text("Set your first intention")
        } else {
            Text("Choose an intention", tableName: "Stillwater")
        }
    }

    private func controls(hasFocus: Bool) -> some View {
        HStack(spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    if hasFocus {
                        gardenButton
                        homeButton.labelStyle(.iconOnly)
                    } else {
                        homeButton
                        gardenButton.labelStyle(.iconOnly)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                HStack(spacing: 8) {
                    homeButton
                    gardenButton
                }
                .labelStyle(.iconOnly)
            }
            Spacer(minLength: 0)
            if #available(visionOS 26, *) {
                Button {
                    showingWidgetHelp = true
                } label: {
                    Label {
                        Text("Place a widget", tableName: "Stillwater")
                    } icon: {
                        Image(systemName: "square.grid.2x2")
                    }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .help(String(localized: "Place a widget", table: "Stillwater"))
                .accessibilityIdentifier("stillwater-widget-help")
                .popover(isPresented: $showingWidgetHelp) {
                    Text("In the Widgets app, add Intention Reminder to keep your intention on a nearby surface.", tableName: "Stillwater")
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(22)
                        .frame(idealWidth: 310, maxWidth: 380)
                }
            }
        }
    }

    private var gardenButton: some View {
        Button {
            Task {
                await session.start(open: openImmersiveSpace, dismissWindow: dismissWindow, returningTo: .reminder)
            }
        } label: {
            Label {
                Text("Enter the garden", tableName: "Stillwater")
            } icon: {
                Image(systemName: "visionpro")
            }
        }
        .buttonStyle(.borderedProminent)
        .tint(StillwaterInk.gold)
        .foregroundStyle(StillwaterInk.shore)
        .disabled(session.phase != .closed)
        .help(String(localized: "Enter the garden", table: "Stillwater"))
        .accessibilityIdentifier("stillwater-reminder-enter")
    }

    private var homeButton: some View {
        Button("Open Attunetion", systemImage: "house") {
            session.showHome(openWindow: openWindow, dismissWindow: dismissWindow)
        }
        .buttonStyle(.bordered)
        .disabled(session.phase != .closed)
        .help(Text("Open Attunetion"))
        .accessibilityIdentifier("stillwater-reminder-home")
    }
}
#endif
