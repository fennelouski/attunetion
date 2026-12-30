#if os(iOS)
import SwiftData
import SwiftUI

/// The first interaction is the same decision the user comes back for each day.
struct FirstIntentionPage: View {
    @Binding var draft: String
    let onComplete: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var theme: AppThemeManager
    @State private var choice: Idea? = .presence
    @State private var scope: IntentionScope = .day
    @State private var saveError: String?
    @FocusState private var writing: Bool

    private enum Idea: CaseIterable {
        case presence, kindness, creativity

        var title: String {
            switch self {
            case .presence: String(localized: "Be present")
            case .kindness: String(localized: "Show kindness to others")
            case .creativity: String(localized: "Create something new")
            }
        }

        var symbol: String {
            switch self {
            case .presence: "sun.max"
            case .kindness: "heart"
            case .creativity: "paintbrush"
            }
        }

        var ink: Color {
            switch self {
            case .presence: Color(hex: "#955408")
            case .kindness: Color(hex: "#934739")
            case .creativity: Color(hex: "#346362")
            }
        }

        var paper: Color {
            switch self {
            case .presence: Color(hex: "#FBE9C9")
            case .kindness: Color(hex: "#F7E1D9")
            case .creativity: Color(hex: "#DCEDE9")
            }
        }
    }

    private var text: String {
        choice?.title ?? draft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var accent: Color { theme.accentColor(for: scheme).toSwiftUIColor() }
    private var ink: Color { theme.primaryTextColor(for: scheme).toSwiftUIColor() }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 760 && !typeSize.isAccessibilitySize
            let topInset = proxy.safeAreaInsets.top
            let layout = wide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            ScrollView {
                layout {
                    introduction
                        .padding(.top, topInset)
                        .frame(width: wide ? proxy.size.width * 0.45 : nil)
                        .frame(minHeight: topInset + (wide ? proxy.size.height : min(372, max(190, proxy.size.height * 0.39))))
                        .background { landscape }
                    VStack(spacing: 16) {
                        periodPicker
                        VStack(spacing: 8) {
                            ForEach(Idea.allCases, id: \.self) { idea in
                                suggestion(idea)
                            }
                            customField
                        }
                        Spacer(minLength: 0)
                        if !writing { saveButton }
                    }
                    .padding(.horizontal, wide ? 32 : 22)
                    .padding(.top, wide ? 36 + topInset : 12)
                    .padding(.bottom, 18)
                    .frame(maxWidth: 510)
                    .frame(maxWidth: .infinity, maxHeight: wide ? 520 : .infinity)
                }
                .frame(minHeight: proxy.size.height + topInset)
            }
            .ignoresSafeArea(edges: .top)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if writing {
                    saveButton
                        .padding(.horizontal, 22)
                        .padding(.vertical, 8)
                        .frame(maxWidth: 510)
                        .background(AppBackground(themeManager: theme))
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(AppBackground(themeManager: theme))
        .onChange(of: writing) {
            if writing { choice = nil }
        }
        .alert("Could Not Save Intention", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: {
            Text(saveError ?? "")
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 8) {
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "sun.horizon")
                        .font(.title2)
                        .foregroundStyle(StillwaterInk.gold)
                        .accessibilityHidden(true)
                    Text("Attunetion")
                        .font(.system(.title3, design: .serif, weight: .medium))
                }
                Spacer(minLength: 4)
                Button("Skip", action: onComplete)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(.black.opacity(typeSize.isAccessibilitySize ? 0.55 : 0.25), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.35)))
                    .buttonStyle(.plain)
            }
            Spacer(minLength: 12)
            Text("What do you want to focus on?")
                .font(.system(.largeTitle, design: .serif, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 305, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var landscape: some View {
        StillwaterArtwork()
            .overlay {
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.48), location: 0),
                    .init(color: typeSize.isAccessibilitySize ? .black.opacity(0.45) : .clear, location: 0.38),
                    .init(color: StillwaterInk.shore.opacity(0.68), location: 0.70),
                    .init(color: StillwaterInk.shore.opacity(0.94), location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea(edges: .horizontal)
    }

    private var periodPicker: some View {
        HStack {
            Menu {
                Picker("Scope", selection: $scope) {
                    ForEach(IntentionScope.allCases, id: \.self) { period in
                        Label(period.currentTitle, systemImage: period.stillwaterSymbol).tag(period)
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    if !typeSize.isAccessibilitySize { Image(systemName: "calendar") }
                    Text(scope.currentTitle).fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.down").font(.caption.bold())
                }
                .font(.headline)
                .foregroundStyle(accent)
                .frame(minHeight: 44)
            }
            .accessibilityIdentifier("first-period")
            Spacer()
            if !typeSize.isAccessibilitySize && scope == .day {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryTextColor(for: scheme).toSwiftUIColor())
            }
        }
    }

    private func suggestion(_ idea: Idea) -> some View {
        let selected = choice == idea
        return Button {
            writing = false
            choice = idea
        } label: {
            HStack(spacing: 14) {
                if !typeSize.isAccessibilitySize {
                    Image(systemName: idea.symbol)
                        .font(.title3)
                        .foregroundStyle(idea.ink)
                        .frame(width: 40, height: 40)
                        .background(idea.paper, in: Circle())
                }
                Text(idea.title)
                    .font(.body.weight(selected ? .semibold : .regular))
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(ink)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(selected ? accent : ink.opacity(0.5))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background { background(selected) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(idea.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var customField: some View {
        HStack(spacing: 14) {
            if !typeSize.isAccessibilitySize {
                Image(systemName: "pencil.line")
                    .font(.title3)
                    .foregroundStyle(accent)
                    .frame(width: 40, height: 40)
                    .accessibilityHidden(true)
            }
            TextField("Enter your intention", text: $draft,
                      prompt: Text("Enter your intention").foregroundColor(theme.secondaryTextColor(for: scheme).toSwiftUIColor()),
                      axis: .vertical)
                .focused($writing)
                .lineLimit(1...4)
                .font(.body)
                .foregroundStyle(ink)
                .tint(accent)
                .frame(minHeight: 44)
                .accessibilityIdentifier("first-draft")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background { background(choice == nil) }
        .contentShape(.rect)
        .onTapGesture {
            if !writing { writing = true }
        }
    }

    private func background(_ selected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return shape.fill(selected ? accent.opacity(0.08) : (scheme == .dark ? .white.opacity(0.045) : .white))
            .overlay(shape.strokeBorder(selected ? accent : ink.opacity(0.14), lineWidth: selected ? 1.6 : 1))
    }

    private var saveButton: some View {
        Button(action: save) {
            HStack {
                Text("Set Intention").fixedSize(horizontal: false, vertical: true)
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "arrow.forward").accessibilityHidden(true)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 22)
            .font(.headline)
            .foregroundStyle(theme.buttonTextColor(for: scheme).toSwiftUIColor())
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(theme.buttonBackgroundColor(for: scheme).toSwiftUIColor(), in: Capsule())
        }
        .buttonStyle(.plain)
        .opacity(text.isEmpty ? 0.5 : 1)
        .disabled(text.isEmpty)
        .accessibilityIdentifier("first-save")
    }

    private func save() {
        guard !text.isEmpty else { return }
        let preferences = UserPreferencesRepository(modelContext: modelContext).getPreferences()
        let themes = ThemeRepository(modelContext: modelContext)
        let themeID = preferences?.defaultThemeId.flatMap { themes.getTheme(byId: $0)?.id }
        let intention = Intention(text: text, scope: scope, date: .now, themeId: themeID,
                                  themeSetAt: themeID == nil ? nil : .now, customFont: preferences?.defaultFont)
        do {
            try IntentionsViewModel(modelContext: modelContext).addIntention(intention)
            HapticFeedback.medium()
            onComplete()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
#endif
