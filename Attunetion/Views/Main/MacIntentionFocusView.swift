#if os(macOS)
import SwiftUI

struct MacIntentionFocusView: View {
    @Environment(\.appearsActive) private var appearsActive
    @State private var sound = StillwaterSound()
    @ScaledMetric(relativeTo: .largeTitle) private var intentionSize = 30.0

    let intention: Intention?
    let hasIntentions: Bool
    let isCompact: Bool
    let openLibrary: () -> Void
    let createIntention: () -> Void
    let chooseIntention: () -> Void
    let suggestIntention: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { geometry in
                ScrollView {
                    focusText
                        .frame(maxWidth: isCompact ? 600 : 760, alignment: .leading)
                        .padding(.horizontal, isCompact ? 24 : 60)
                        .padding(.vertical, isCompact ? 16 : 32)
                        .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .leading)
                }
                .scrollBounceBehavior(.basedOnSize)
            }

            HStack {
                actions
                Spacer(minLength: 8)
                Button("Generate Personalized Intentions", systemImage: "sparkles", action: suggestIntention)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .help(Text("Generate Personalized Intentions"))
                    .accessibilityIdentifier("personalized-intentions")

                if !isCompact || sound.enabled {
                    Button {
                        sound.toggle()
                    } label: {
                        Label {
                            Text(sound.enabled ? "Sound on" : "Sound off", tableName: "Stillwater")
                        } icon: {
                            Image(systemName: sound.enabled ? "speaker.wave.2" : "speaker.slash")
                        }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("mac-focus-sound")
                    .help(Text(sound.enabled ? "Sound on" : "Sound off", tableName: "Stillwater"))
                }
            }
                .padding(.horizontal, isCompact ? 20 : 32)
                .padding(.vertical, isCompact ? 14 : 20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(StillwaterInk.shore.opacity(0.35))
        }
        .foregroundStyle(StillwaterInk.paper)
        .background {
            StillwaterLandscapeBackdrop()
                .overlay(StillwaterInk.shore.opacity(isCompact ? 0.36 : 0.21))
                .accessibilityHidden(true)
        }
        .onAppear { sound.setSceneActive(appearsActive) }
        .onChange(of: appearsActive) { _, active in
            sound.setSceneActive(active)
        }
        .onDisappear { sound.close() }
    }

    private var focusText: some View {
        VStack(alignment: .leading, spacing: isCompact ? 10 : 18) {
            if let intention {
                Label {
                    HStack(spacing: 6) {
                        Text(verbatim: intention.scope.displayName)
                        Text(intention.date, format: .dateTime.month(.abbreviated).day())
                    }
                } icon: {
                    Image(systemName: intention.scope.stillwaterSymbol)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(StillwaterInk.gold)

                Text(verbatim: intention.text)
                    .font(.system(size: intentionSize * (isCompact ? 1 : 1.55),
                                  design: FontOption.option(for: intention.customFont)?.design ?? .serif))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("mac-focus-intention")

                if !isCompact, let quote = intention.quote, !quote.isEmpty {
                    Text(verbatim: quote)
                        .font(.title3.italic())
                        .foregroundStyle(StillwaterInk.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else if hasIntentions {
                Text("Choose an intention", tableName: "Stillwater")
                    .font(.system(.largeTitle, design: .serif))
                    .accessibilityAddTraits(.isHeader)
            } else {
                Text("Set your first intention")
                    .font(.system(.largeTitle, design: .serif))
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
    }

    private var actions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { actionButtons }
                .fixedSize(horizontal: true, vertical: false)
            HStack(spacing: 10) { actionButtons }
                .labelStyle(.iconOnly)
        }
    }

    @ViewBuilder private var actionButtons: some View {
        Button("All Intentions", systemImage: "list.bullet", action: openLibrary)
            .buttonStyle(MacPrimaryButtonStyle(background: StillwaterInk.gold, foreground: StillwaterInk.shore))
            .help(Text("All Intentions"))
            .accessibilityIdentifier("mac-open-library")

        if let intention {
            NavigationLink(value: intention.id) {
                Label("Details", systemImage: "info.circle")
            }
            .buttonStyle(.bordered)
            .help(Text("Details"))
        } else {
            Button("Create Intention", systemImage: "plus", action: createIntention)
                .buttonStyle(.bordered)
                .help(Text("Create Intention"))
        }

        if hasIntentions {
            Button(action: chooseIntention) {
                Label {
                    Text("Choose an intention", tableName: "Stillwater")
                } icon: {
                    Image(systemName: "list.bullet.circle")
                }
            }
            .buttonStyle(.bordered)
            .help(Text("Choose an intention", tableName: "Stillwater"))
            .accessibilityIdentifier("mac-choose-focus")
        }
    }
}
#endif
