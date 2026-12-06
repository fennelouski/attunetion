import SwiftUI

#if os(iOS) || os(macOS)
struct WidgetSetupGuideView: View {
    @EnvironmentObject private var themeManager: AppThemeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var step: WidgetSetupStep = .open
    #if os(iOS)
    @State private var placement: WidgetSetupPlacement = .home
    #else
    private let placement: WidgetSetupPlacement = .desktop
    #endif

    private var accent: Color { themeManager.accentColor(for: colorScheme).toSwiftUIColor() }
    private var ink: Color { themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Keep your intention in view")
                    .font(.system(.largeTitle, design: .serif).weight(.regular))
                    .foregroundStyle(ink)
                    .accessibilityAddTraits(.isHeader)

                #if os(iOS)
                placementPicker
                #endif

                WidgetSetupIllustration(placement: placement, step: step)

                VStack(spacing: 0) {
                    ForEach(WidgetSetupStep.allCases) { item in
                        if item != .open {
                            Divider().padding(.leading, 52)
                        }
                        stepRow(item)
                    }
                }
                .background(accent.opacity(0.07), in: .rect(cornerRadius: 22))
            }
            .frame(maxWidth: 480)
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { AppBackground(themeManager: themeManager) }
        .navigationTitle("Add a Widget")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    #if os(iOS)
    private var placementPicker: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 4))
            : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            ForEach(WidgetSetupPlacement.allCases) { item in
                Button {
                    guard placement != item else { return }
                    update {
                        placement = item
                        step = .open
                    }
                } label: {
                    Label(item.title, systemImage: item.symbol)
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(accent.opacity(placement == item ? 0.25 : 0), in: .rect(cornerRadius: 12))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .foregroundStyle(ink)
                .accessibilityAddTraits(placement == item ? .isSelected : [])
            }
        }
        .padding(4)
        .background(accent.opacity(0.10), in: .rect(cornerRadius: 16))
    }
    #endif

    private func stepRow(_ item: WidgetSetupStep) -> some View {
        let isSelected = step == item
        return Button {
            update { step = item }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Text(item.rawValue, format: .number)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .padding(6)
                    .frame(minWidth: 28, minHeight: 28)
                    .background(accent.opacity(isSelected ? 0.28 : 0.10), in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.title)
                        .font(.headline)
                    if isSelected {
                        Text(placement.instruction(for: item))
                            .font(.subheadline)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .id(placement)
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
                Image(systemName: isSelected ? "chevron.down" : "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .padding(.top, 8)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(ink)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("widget-setup.step.\(item.rawValue)")
    }

    private func update(_ action: () -> Void) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.26), action)
    }
}

private enum WidgetSetupStep: Int, CaseIterable, Identifiable {
    case open = 1, find, place

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .open: "Open the gallery"
        case .find: "Find your widget"
        case .place: "Put it in place"
        }
    }
}

private enum WidgetSetupPlacement: CaseIterable, Identifiable {
    #if os(iOS)
    case home, lock
    #else
    case desktop
    #endif

    var id: Self { self }

    #if os(iOS)
    var title: LocalizedStringKey { self == .home ? "Home Screen" : "Lock Screen" }
    var symbol: String { self == .home ? "square.grid.2x2" : "lock" }
    #endif

    func instruction(for step: WidgetSetupStep) -> LocalizedStringKey {
        switch step {
        case .open:
            #if os(iOS)
            if self == .lock {
                return "Touch and hold the Lock Screen. Tap Customize, choose Lock Screen, then tap Add Widgets."
            }
            if #available(iOS 18, *) {
                return "Touch and hold an empty spot on the Home Screen until the apps jiggle. Tap Edit, then Add Widget."
            }
            return "Touch and hold an empty spot on the Home Screen until the apps jiggle. Tap the plus button in the upper-left corner."
            #else
            return "Control-click the desktop and choose Edit Widgets."
            #endif
        case .find:
            let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Attunetion"
            let widgetName = String(localized: "Daily Intention")
            return "Choose \(appName) in the widget gallery and look for \(widgetName)."
        case .place:
            #if os(iOS)
            if self == .lock {
                return "Tap the widget or drag it into the widget area. Close the picker, then tap Done."
            }
            return "Pick a size, tap Add Widget, then tap Done."
            #else
            return "Drag the size you want onto the desktop, then click Done."
            #endif
        }
    }
}

private struct WidgetSetupIllustration: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let placement: WidgetSetupPlacement
    let step: WidgetSetupStep

    private let mint = Color(red: 0.78, green: 0.94, blue: 0.87)

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.18, blue: 0.22), Color(red: 0.09, green: 0.31, blue: 0.30)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(colors: [mint.opacity(0.25), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 240)
            ForEach([248.0, 290.0, 332.0], id: \.self) { diameter in
                Circle()
                    .strokeBorder(mint.opacity(0.12))
                    .frame(width: diameter, height: diameter)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .offset(x: 74, y: 104)
            }
            ZStack {
                if step == .find {
                    gallery
                } else {
                    screen
                }
            }
            .id(Scene(placement: placement, step: step))
            .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: 5)))
        }
        .frame(height: 214)
        .clipShape(.rect(cornerRadius: 24))
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var screen: some View {
        VStack(spacing: 10) {
            #if os(iOS)
            if placement == .lock {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(mint)
                Text(verbatim: "9:41")
                    .font(.system(size: 36, weight: .light, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
            } else {
                appTiles
            }
            #else
            Capsule().fill(.white.opacity(0.23)).frame(width: 118, height: 4)
            #endif

            if step == .place {
                exampleWidget
            } else {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(mint.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [4, 5]))
                    .frame(width: 128, height: 52)
                    .overlay {
                        WidgetSetupCue(symbol: "plus", tint: mint)
                    }
            }
        }
        .padding(16)
        .frame(width: 182, height: 154)
        .background(.white.opacity(0.07), in: .rect(cornerRadius: 25))
        .overlay { RoundedRectangle(cornerRadius: 25).strokeBorder(.white.opacity(0.24)) }
        .overlay(alignment: .bottomTrailing) {
            if step == .place {
                WidgetSetupCue(symbol: "checkmark", tint: mint)
                    .offset(x: 9, y: 7)
            }
        }
    }

    private var gallery: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .semibold))
                Text(String(localized: "Daily Intention"))
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(mint)
            .padding(.horizontal, 12)
            .frame(height: 29)
            .background(.white.opacity(0.12), in: .capsule)
            exampleWidget
            HStack(spacing: 5) {
                Circle().fill(mint)
                Circle().fill(mint.opacity(0.30))
                Circle().fill(mint.opacity(0.30))
            }
            .frame(height: 4)
        }
        .padding(15)
        .frame(width: 206)
        .background(Color(red: 0.14, green: 0.29, blue: 0.30), in: .rect(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(mint.opacity(0.30)) }
    }

    private var appTiles: some View {
        HStack(spacing: 8) {
            ForEach(["camera", "map", "music.note", "sun.max"], id: \.self) { symbol in
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(mint.opacity(0.85))
                    .frame(width: 26, height: 26)
                    .background(mint.opacity(0.13), in: .rect(cornerRadius: 7))
            }
        }
    }

    private var exampleWidget: some View {
        VStack(spacing: 4) {
            Text("TODAY")
                .font(.system(size: 8, weight: .semibold))
                .tracking(1.6)
            Text("Be present")
                .font(.system(size: 17, design: .serif))
                .minimumScaleFactor(0.65)
                .lineLimit(1)
        }
        .foregroundStyle(Color(red: 0.06, green: 0.23, blue: 0.21))
        .padding(.horizontal, 7)
        .frame(width: 128, height: 55)
        .background(
            LinearGradient(colors: [Color(red: 0.91, green: 0.98, blue: 0.92), mint], startPoint: .top, endPoint: .bottom),
            in: .rect(cornerRadius: 14)
        )
    }

    private struct Scene: Hashable {
        let placement: WidgetSetupPlacement
        let step: WidgetSetupStep
    }
}

private struct WidgetSetupCue: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    let symbol: String
    let tint: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color(red: 0.06, green: 0.23, blue: 0.21))
            .frame(width: 29, height: 29)
            .background(tint, in: .circle)
            .keyframeAnimator(initialValue: CGFloat(1), trigger: appeared) { cue, scale in
                cue
                    .background { Circle().strokeBorder(tint.opacity(0.32)).padding(-4).scaleEffect(scale) }
            } keyframes: { _ in
                LinearKeyframe(1, duration: 0.12)
                CubicKeyframe(1.28, duration: 0.35)
                CubicKeyframe(1, duration: 0.45)
            }
            .onAppear {
                if !reduceMotion { appeared = true }
            }
    }
}

#Preview {
    NavigationStack {
        WidgetSetupGuideView()
    }
    .environmentObject(AppThemeManager())
}
#endif
