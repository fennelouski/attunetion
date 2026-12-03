#if os(visionOS)
import SwiftData
import SwiftUI

struct StillwaterHome: View {
    @Binding var pendingURL: URL?

    var body: some View {
        StillwaterFocusReader { selection in
            StillwaterHomeContent(pendingURL: $pendingURL, selection: selection)
        }
    }
}

private struct StillwaterHomeContent: View {
    @Binding var pendingURL: URL?
    let selection: StillwaterSelection

    @Environment(StillwaterSession.self) private var session
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var showingLibrary = false
    @State private var sheet: HomeSheet?

    private enum HomeSheet: Identifiable {
        case choose, guide, create(IntentionsViewModel)

        var id: String {
            switch self {
            case .choose: "choose"
            case .guide: "guide"
            case .create: "create"
            }
        }
    }

    private var intentions: [Intention] { selection.intentions }
    private var focus: Intention? { selection.focus }

    private var shelfIntentions: [Intention] {
        var items = Array(selection.currentIntentions.prefix(3))
        for intention in intentions where items.count < 3 && !items.contains(where: { $0.id == intention.id }) {
            items.append(intention)
        }
        if let focus, !items.contains(where: { $0.id == focus.id }) {
            items = Array(items.prefix(2)) + [focus]
        }
        return items
    }

    var body: some View {
        @Bindable var session = session
        Group {
            if showingLibrary {
                IntentionsListView(pendingURL: $pendingURL)
                    .ornament(attachmentAnchor: .scene(.bottom)) {
                        Button {
                            showingLibrary = false
                        } label: {
                            Label {
                                Text("Stillwater", tableName: "Stillwater")
                            } icon: {
                                Image(systemName: "chevron.backward")
                            }
                        }
                        .buttonStyle(.bordered)
                        .glassBackgroundEffect(in: Capsule())
                        .accessibilityIdentifier("stillwater-return")
                    }
            } else {
                landing
            }
        }
        .sheet(item: $sheet, onDismiss: followPendingLink) { route in
            switch route {
            case .create(let model):
                NewIntentionView(viewModel: model)
            case .guide:
                IntentionGuideView(modelContext: modelContext)
            case .choose:
                StillwaterChooser(intentions: intentions, selectedID: selection.explicitID) { selection in
                    session.selectedIntentionID = selection
                    sheet = nil
                }
            }
        }
        .alert(String(localized: "The garden couldn’t open. Try again.", table: "Stillwater"), isPresented: $session.openFailed) {
            Button("OK", role: .cancel) {}
        }
        .onChange(of: pendingURL, initial: true) { _, _ in followPendingLink() }
        #if DEBUG && targetEnvironment(simulator)
        .onAppear {
            let environment = ProcessInfo.processInfo.environment
            if environment["ATTUNETION_TEST_LIBRARY"] == "store",
               ["detail", "guide"].contains(environment["ATTUNETION_TEST_SCENE"] ?? "") {
                showingLibrary = true
            }
        }
        #endif
    }

    private var landing: some View {
        GeometryReader { geometry in
            let margin: CGFloat = geometry.size.width < 720 ? 28 : 44
            let stackShelf = geometry.size.width < 760 || dynamicTypeSize.isAccessibilitySize

            ScrollView {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 30) {
                        masthead
                        Spacer(minLength: 15)
                        StillwaterFocus(
                            intention: focus,
                            referenceDate: selection.date,
                            isAvailable: session.phase == .closed,
                            start: {
                                Task { await session.start(open: openImmersiveSpace, dismissWindow: dismissWindow) }
                            },
                            openReminder: {
                                session.showReminder(openWindow: openWindow, dismissWindow: dismissWindow)
                            }
                        )
                        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : max(310, geometry.size.width * 0.60),
                               alignment: .leading)
                    }
                    .padding(.horizontal, margin)
                    .padding(.top, 30)
                    .padding(.bottom, 36)
                    .frame(maxWidth: .infinity, minHeight: max(350, geometry.size.height - (intentions.isEmpty ? 120 : 186)),
                           alignment: .leading)
                    .background { StillwaterLandscapeBackdrop() }

                    shelf(stacked: stackShelf)
                        .padding(.horizontal, margin)
                        .padding(.vertical, 18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(StillwaterInk.shore)
        }
        .foregroundStyle(StillwaterInk.paper)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stillwater-home")
    }

    private var masthead: some View {
        HStack(alignment: .center) {
            HStack(spacing: 12) {
                StillwaterSeal()
                    .foregroundStyle(StillwaterInk.gold)
                    .frame(width: 36, height: 38)
                    .accessibilityHidden(true)
                Text("Stillwater", tableName: "Stillwater")
                    .font(.system(.title, design: .serif, weight: .regular))
            }
            Spacer(minLength: 12)
            Button {
                showingLibrary = true
            } label: {
                Label {
                    Text("Intention library", tableName: "Stillwater")
                } icon: {
                    Image(systemName: "books.vertical")
                }
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("stillwater-library")
        }
    }

    @ViewBuilder
    private func shelf(stacked: Bool) -> some View {
        if intentions.isEmpty {
            let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                 : AnyLayout(HStackLayout(spacing: 16))
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Set your first intention")
                        .font(.system(.title3, design: .serif))
                        .accessibilityAddTraits(.isHeader)
                    Button("How to create good intentions") { sheet = .guide }
                        .font(.subheadline)
                        .foregroundStyle(StillwaterInk.secondary)
                        .buttonStyle(.borderless)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                newIntentionButton
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        chooseButton
                        Spacer(minLength: 16)
                        newIntentionButton
                    }
                    VStack(alignment: .leading) {
                        chooseButton
                        newIntentionButton
                    }
                }
                let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                     : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
                layout {
                    ForEach(shelfIntentions, id: \.id) { intention in
                        StillwaterShelfChoice(intention: intention, isSelected: intention.id == focus?.id) {
                            session.selectedIntentionID = intention.id
                        }
                    }
                }
            }
        }
    }

    private var chooseButton: some View {
        Button {
            sheet = .choose
        } label: {
            HStack(spacing: 10) {
                Text("Choose an intention", tableName: "Stillwater")
                    .font(.system(.title3, design: .serif))
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(StillwaterInk.secondary)
            }
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("stillwater-choose")
    }

    private var newIntentionButton: some View {
        Button("New Intention", systemImage: "plus") {
            sheet = .create(IntentionsViewModel(modelContext: modelContext))
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier("stillwater-new")
    }

    private func followPendingLink() {
        guard let url = pendingURL, !showingLibrary else { return }
        guard IntentionLink(url: url) != nil else {
            pendingURL = nil
            return
        }
        if sheet != nil {
            sheet = nil
        } else {
            // The library owns deep-link validation, navigation and missing-record feedback.
            showingLibrary = true
        }
    }
}

private struct StillwaterFocus: View {
    let intention: Intention?
    let referenceDate: Date
    let isAvailable: Bool
    let start, openReminder: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var typeSize: CGFloat = 62

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                if let intention {
                    Image(systemName: intention.scope.stillwaterSymbol)
                        .accessibilityHidden(true)
                    Text(verbatim: intention.scope.displayName)
                    Circle()
                        .fill(StillwaterInk.gold)
                        .frame(width: 3, height: 3)
                        .accessibilityHidden(true)
                }
                Text(intention?.date ?? referenceDate, format: .dateTime.month(.wide).day().year())
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(StillwaterInk.gold)
            .accessibilityElement(children: .combine)

            Group {
                if let intention {
                    Text(verbatim: intention.text)
                } else {
                    Text("A moment of stillness", tableName: "Stillwater")
                }
            }
            .font(.system(size: typeSize * ((intention?.text.count ?? 0) > 90 ? 0.7 : 1),
                          weight: .regular, design: FontOption.option(for: intention?.customFont)?.design ?? .serif))
            .lineLimit(4)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("stillwater-focus")

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    gardenAction
                    reminderAction
                }
                VStack(alignment: .leading, spacing: 10) {
                    gardenAction
                    reminderAction
                }
            }
            .padding(.top, 6)
        }
    }

    private var gardenAction: some View {
        HStack(spacing: 10) {
            Button(action: start) {
                Label {
                    Text("Enter the garden", tableName: "Stillwater")
                } icon: {
                    Image(systemName: "visionpro")
                }
                .font(.headline)
                .padding(.horizontal, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(StillwaterInk.gold)
            .foregroundStyle(StillwaterInk.shore)
            .disabled(!isAvailable)
            .accessibilityIdentifier("stillwater-enter")

            HStack(spacing: 5) {
                Image(systemName: "clock")
                Text(Duration.seconds(60), format: .units(allowed: [.minutes], width: .abbreviated))
            }
            .font(.subheadline)
            .accessibilityElement(children: .combine)
        }
    }

    private var reminderAction: some View {
        Button(action: openReminder) {
            Label {
                Text("Open reminder", tableName: "Stillwater")
            } icon: {
                Image(systemName: "macwindow")
            }
        }
        .buttonStyle(.bordered)
        .disabled(!isAvailable)
        .accessibilityIdentifier("stillwater-open-reminder")
    }
}

struct StillwaterLandscapeBackdrop: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                StillwaterInk.shore
                Image(decorative: "StillwaterLandscape")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
                LinearGradient(stops: [
                    .init(color: StillwaterInk.shore.opacity(0.82), location: 0),
                    .init(color: StillwaterInk.shore.opacity(0.56), location: 0.34),
                    .init(color: .clear, location: 0.76)
                ], startPoint: .leading, endPoint: .trailing)
                LinearGradient(stops: [
                    .init(color: .clear, location: 0.67),
                    .init(color: StillwaterInk.shore.opacity(0.32), location: 0.88),
                    .init(color: StillwaterInk.shore, location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct StillwaterShelfChoice: View {
    let intention: Intention
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 12) {
                Capsule()
                    .fill(isSelected ? StillwaterInk.gold : StillwaterInk.secondary.opacity(0.25))
                    .frame(width: 2)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Image(systemName: intention.scope.stillwaterSymbol)
                        Text(verbatim: intention.scope.displayName)
                        if isSelected {
                            Image(systemName: "checkmark")
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isSelected ? StillwaterInk.gold : StillwaterInk.secondary)

                    Text(verbatim: intention.text)
                        .font(.body.weight(.medium))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(minHeight: 64, alignment: .leading)
            .contentShape(.rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityLabel(Text(verbatim: "\(intention.scope.displayName), \(intention.text)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("stillwater-intention-\(intention.id.uuidString)")
    }
}

private struct StillwaterChooser: View {
    let intentions: [Intention]
    let selectedID: UUID?
    let select: (UUID?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var matches: [Intention] {
        search.isEmpty ? intentions : intentions.filter { $0.text.localizedStandardContains(search) }
    }

    var body: some View {
        NavigationStack {
            List {
                if search.isEmpty {
                    Button {
                        select(nil)
                    } label: {
                        HStack {
                            Label {
                                Text("Follow current intention", tableName: "Stillwater")
                            } icon: {
                                Image(systemName: "calendar")
                            }
                            Spacer()
                            if selectedID == nil { Image(systemName: "checkmark") }
                        }
                    }
                    .accessibilityAddTraits(selectedID == nil ? .isSelected : [])
                    .accessibilityIdentifier("stillwater-follow-current")
                }
                ForEach(matches, id: \.id) { intention in
                    Button {
                        select(intention.id)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 8) {
                                    Text(verbatim: intention.scope.displayName)
                                    Text(intention.date, format: .dateTime.year().month().day())
                                }
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                Text(verbatim: intention.text)
                            }
                            Spacer()
                            if intention.id == selectedID {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                    .accessibilityAddTraits(intention.id == selectedID ? .isSelected : [])
                    .accessibilityIdentifier("stillwater-choice-\(intention.id.uuidString)")
                }
            }
            .overlay {
                if !search.isEmpty && matches.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
            .searchable(text: $search, prompt: Text("Search intentions..."))
            .navigationTitle(String(localized: "Choose an intention", table: "Stillwater"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct StillwaterSeal: View {
    var body: some View {
        Canvas { context, size in
            // A reflected moon at the horizon, drawn as one mark at any display scale.
            let width = size.width
            let height = size.height
            let disk = CGRect(x: width * 0.29, y: height * 0.03, width: width * 0.42, height: width * 0.42)
            context.fill(Path(ellipseIn: disk), with: .foreground)
            for (fraction, y) in [(0.98, 0.55), (0.72, 0.69), (0.39, 0.82)] {
                let lineWidth = width * fraction
                let rect = CGRect(x: (width - lineWidth) / 2, y: height * y, width: lineWidth, height: 1.6)
                context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .foreground)
            }
        }
    }
}

enum StillwaterInk {
    static let shore = Color(red: 0.038, green: 0.104, blue: 0.113)
    static let paper = Color(red: 0.979, green: 0.965, blue: 0.913)
    static let secondary = Color(red: 0.735, green: 0.806, blue: 0.786)
    static let gold = Color(red: 0.94, green: 0.832, blue: 0.657)
}

extension IntentionScope {
    var stillwaterSymbol: String {
        switch self {
        case .day: "sun.max"
        case .week: "moon.stars"
        case .month: "moonphase.waxing.crescent"
        case .season: "leaf"
        case .year: "tree"
        }
    }
}
#endif
