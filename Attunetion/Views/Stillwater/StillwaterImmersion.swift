#if os(visionOS)
import Accessibility
import AVFAudio
import SwiftUI

/// The garden is open-ended. The user can start, interrupt or repeat a guided minute inside it.
struct StillwaterImmersion: View {
    let focus: String?
    @Environment(StillwaterSession.self) private var session
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissImmersiveSpace) private var dismissSpace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var guide = StillwaterMinute()
    @State private var sound = StillwaterSound()
    @State private var controlsCollapsed = false

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 0.5 : 1.0 / 15, paused: !guide.running)) { _ in
            let elapsed = guide.elapsed
            StillwaterGarden(breath: guide.light(at: elapsed), isStill: reduceMotion || guide.mode == .paused || scenePhase != .active,
                             completedMinutes: guide.completedMinutes, controlsCollapsed: controlsCollapsed) {
                if session.phase == .open || session.phase == .closing {
                    controls(at: elapsed)
                        .disabled(session.phase == .closing)
                }
            }
        }
        .onDisappear {
            sound.close()
            session.disappeared(openWindow: openWindow)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase != .active { guide.pause() }
            sound.setSceneActive(phase == .active)
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notification in
            sound.handleInterruption(notification)
        }
        .task(id: guide.startTime) {
            guard guide.running else { return }
            do {
                try await Task.sleep(for: .seconds(StillwaterMinute.duration - guide.elapsed))
                guide.finish()
            } catch { /* A pause, restart or exit cancelled this interval. */ }
        }
    }

    private func controls(at elapsed: Double) -> some View {
        StillwaterControls(
            focus: focus,
            mode: guide.mode,
            elapsed: elapsed,
            soundEnabled: sound.enabled,
            collapsed: $controlsCollapsed,
            begin: { guide.begin() },
            pause: { guide.pause() },
            resume: { guide.resume() },
            finish: { guide.finish() },
            toggleSound: sound.toggle,
            showReminder: {
                Task { await session.leave(to: .reminder, openWindow: openWindow, dismissSpace: dismissSpace) }
            },
            leave: {
                Task { await session.leave(openWindow: openWindow, dismissSpace: dismissSpace) }
            }
        )
    }
}

private struct StillwaterMinute {
    enum Mode { case idle, guiding, paused, complete }
    static let duration: Double = 60
    private(set) var mode = Mode.idle
    private(set) var completedMinutes = 0
    private(set) var startTime: TimeInterval?
    private var accumulated: TimeInterval = 0
    var running: Bool { mode == .guiding }
    var elapsed: Double {
        let interval = startTime.map { ProcessInfo.processInfo.systemUptime - $0 } ?? 0
        return min(Self.duration, accumulated + interval)
    }

    mutating func begin() {
        accumulated = 0
        resume()
    }

    mutating func resume() {
        startTime = ProcessInfo.processInfo.systemUptime
        mode = .guiding
    }

    mutating func pause() {
        guard running else { return }
        accumulated = elapsed
        startTime = nil
        mode = .paused
    }

    mutating func finish() {
        guard mode == .guiding || mode == .paused else { return }
        completedMinutes += 1
        startTime = nil
        accumulated = 0
        mode = .complete
    }

    func light(at elapsed: Double) -> Double {
        guard mode == .guiding || mode == .paused else { return 0.5 }
        let beat = elapsed.truncatingRemainder(dividingBy: 10)
        let amount = beat < 4 ? beat / 4 : 1 - (beat - 4) / 6
        return (1 - cos(amount * .pi)) * 0.5
    }
}

private struct StillwaterControls: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var textSize
    @ScaledMetric(relativeTo: .title2) private var readingHeight: CGFloat = 104

    let focus: String?
    let mode: StillwaterMinute.Mode
    let elapsed: Double
    let soundEnabled: Bool
    @Binding var collapsed: Bool
    let begin, pause, resume, finish, toggleSound, showReminder, leave: () -> Void

    private let gold = Color(red: 0.97, green: 0.84, blue: 0.65)

    private var cue: LocalizedStringResource {
        switch mode {
        case .idle: LocalizedStringResource("Settle in", table: "Stillwater")
        case .paused, .complete: LocalizedStringResource("Rest here", table: "Stillwater")
        case .guiding:
            elapsed.truncatingRemainder(dividingBy: 10) < 4
                ? LocalizedStringResource("Breathe in", table: "Stillwater")
                : LocalizedStringResource("Breathe out", table: "Stillwater")
        }
    }

    var body: some View {
        Group {
            if collapsed {
                HStack {
                    if textSize.isAccessibilitySize {
                        showButton.labelStyle(.iconOnly)
                    } else {
                        showButton
                    }
                    exitButton
                }
                .padding(5)
                .glassBackgroundEffect(in: Capsule())
            } else {
                expanded
            }
        }
        .onChange(of: cue) { _, next in
            guard voiceOver else { return }
            var words = AttributedString(String(localized: next))
            words.accessibilitySpeechAnnouncementPriority = .low
            AccessibilityNotification.Announcement(words).post()
        }
    }

    private var showButton: some View {
        action("Show controls", icon: "eye", id: "show") { collapsed = false }
    }

    private var expanded: some View {
        VStack(spacing: 10) {
            Text(cue)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(gold)
                .accessibilityIdentifier("stillwater-cue")
            ScrollView {
                Text(verbatim: focus ?? String(localized: "A moment of stillness", table: "Stillwater"))
                    .font(.system(.title2, design: .serif))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("stillwater-garden-focus")
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: min(readingHeight, 250))
            .fixedSize(horizontal: false, vertical: true)

            if mode == .idle {
                Text("Turn the Digital Crown to adjust immersion.", tableName: "Stillwater")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if mode == .guiding || mode == .paused {
                ProgressView(value: elapsed, total: StillwaterMinute.duration)
                    .tint(gold)
                    .frame(maxWidth: 145)
                    .accessibilityHidden(true)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 9) {
                    sessionActions
                    tools
                }
                VStack(spacing: 8) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 9) { sessionActions }
                        VStack(spacing: 6) { sessionActions }
                    }
                    HStack(spacing: 9) { tools }
                }
            }
            .padding(.top, 3)
            action("Show reminder", icon: "macwindow", id: "garden-reminder", perform: showReminder)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
        .frame(width: textSize.isAccessibilitySize ? 510 : 398)
        .background(Color(red: 0.03, green: 0.09, blue: 0.10).opacity(0.75), in: .rect(cornerRadius: 30))
        .glassBackgroundEffect(in: .rect(cornerRadius: 30))
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var sessionActions: some View {
        switch mode {
        case .idle:
            action("Begin", icon: "wind", id: "begin", perform: begin)
        case .guiding:
            action("Pause", icon: "pause.fill", id: "pause", perform: pause)
            action("Finish", icon: "checkmark", id: "finish", perform: finish)
        case .paused:
            action("Resume", icon: "play.fill", id: "resume", perform: resume)
            action("Finish", icon: "checkmark", id: "finish", perform: finish)
        case .complete:
            action("Again", icon: "arrow.counterclockwise", id: "again", perform: begin)
        }
    }

    @ViewBuilder private var tools: some View {
        action(soundEnabled ? "Sound on" : "Sound off",
               icon: soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
               id: "sound", perform: toggleSound)
            .labelStyle(.iconOnly)
            .accessibilityAddTraits(soundEnabled ? .isSelected : [])
        action("Hide controls", icon: "eye.slash", id: "hide") { collapsed = true }
            .labelStyle(.iconOnly)
        exitButton
    }

    private var exitButton: some View {
        action("Return", icon: "rectangle.portrait.and.arrow.right", id: "return", perform: leave)
            .labelStyle(.iconOnly)
    }

    private func action(_ title: LocalizedStringKey, icon: String, id: String,
                        perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label { Text(title, tableName: "Stillwater") } icon: { Image(systemName: icon) }
        }
        .accessibilityIdentifier("stillwater-" + id)
    }
}
#endif
