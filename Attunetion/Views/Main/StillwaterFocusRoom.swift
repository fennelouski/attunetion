#if os(iOS) || os(macOS) || os(visionOS)
import SwiftUI

/// The flat-screen companion to the Stillwater garden. Uses the same bundled
/// landscape and ink colors, without starting an immersive space or audio.
struct IntentionStillwaterRoom: View {
    let intention: Intention
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ripple = UUID()

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack {
                        Label("Stillwater", systemImage: "water.waves")
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Button("Done", systemImage: "xmark") { dismiss() }
                            .labelStyle(.iconOnly)
                            .frame(minWidth: 44, minHeight: 44)
                            .buttonStyle(.bordered)
                            .keyboardShortcut(.cancelAction)
                            .accessibilityIdentifier("stillwater-focus-close")
                    }
                    Spacer(minLength: 12)
                    Text(intention.text)
                        .font(.system(.largeTitle, design: FontOption.option(for: intention.customFont)?.design ?? .serif, weight: .regular))
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 12)
                    Button {
                        ripple = UUID()
                        #if os(iOS)
                        HapticFeedback.light()
                        #endif
                    } label: {
                        Label {
                            Text("Ripple the water", tableName: "Stillwater")
                        } icon: {
                            Image(systemName: "drop.circle")
                        }
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(StillwaterInk.shore.opacity(0.74), in: .capsule)
                    }
                    .buttonStyle(StillwaterPressStyle())
                    .accessibilityIdentifier("stillwater-focus-ripple")
                    .accessibilityHint("A brief ripple appears on the lake")
                    .overlay(alignment: .topTrailing) {
                        if !reduceMotion {
                            StillwaterRipple().id(ripple)
                                .offset(x: 60, y: -32)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .frame(maxWidth: 620, minHeight: max(0, geometry.size.height - 56), alignment: .leading)
                .padding(.horizontal, 26)
                .padding(.vertical, 28)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background { StillwaterLandscapeBackdrop().ignoresSafeArea() }
        .foregroundStyle(StillwaterInk.paper)
        .tint(StillwaterInk.gold)
        .accessibilityIdentifier("stillwater-focus-room")
        #if os(macOS)
        .frame(minWidth: 390, minHeight: 420, idealHeight: 560)
        #endif
    }
}

private struct StillwaterRipple: View {
    @State private var expanded = false
    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { ring in
                Ellipse().strokeBorder(StillwaterInk.gold, lineWidth: 1)
                    .frame(width: CGFloat(56 + ring * 32), height: CGFloat(18 + ring * 11))
                    .scaleEffect(expanded ? 1.35 : 0.35)
                    .opacity(expanded ? 0 : 0.48 - Double(ring) * 0.1)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 1.15)) { expanded = true } }
    }
}

struct StillwaterPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.74 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: configuration.isPressed)
    }
}

struct StillwaterHomeFeature: View {
    let intention: Intention
    let isCurrent: Bool
    let openFocus: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            NavigationLink(value: intention.id) {
                VStack(alignment: .leading, spacing: 10) {
                    Label {
                        if isCurrent { Text("Current intention") }
                        else if intention.date > .now { Text("Next intention") }
                        else { Text("Last intention") }
                    } icon: {
                        Image(systemName: intention.scope.stillwaterSymbol)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(StillwaterInk.gold)
                    Text(intention.text)
                        .font(.system(.title, design: FontOption.option(for: intention.customFont)?.design ?? .serif, weight: .regular))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(intention.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(StillwaterInk.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(StillwaterPressStyle())
            .accessibilityIdentifier("intention-home-feature")
            .accessibilityHint("Opens intention details")

            Button(action: openFocus) {
                Label("Enter Stillwater", systemImage: "water.waves")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(StillwaterInk.paper, in: .capsule)
                    .foregroundStyle(StillwaterInk.shore)
            }
            .buttonStyle(StillwaterPressStyle())
            .accessibilityIdentifier("intention-home-stillwater")
        }
        .padding(22)
        .frame(maxWidth: .infinity, minHeight: 235, alignment: .bottomLeading)
        .background {
            StillwaterLandscapeBackdrop()
            LinearGradient(colors: [StillwaterInk.shore.opacity(0.13), StillwaterInk.shore.opacity(0.84)],
                           startPoint: .top, endPoint: .bottom)
        }
        .foregroundStyle(StillwaterInk.paper)
        .clipShape(.rect(cornerRadius: 24))
        .shadow(color: StillwaterInk.shore.opacity(0.25), radius: 15, x: 0, y: 7)
    }
}
#endif
