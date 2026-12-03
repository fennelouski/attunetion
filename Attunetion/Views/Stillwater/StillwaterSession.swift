#if os(visionOS)
import SwiftUI

@MainActor
@Observable
final class StillwaterSession {
    static let windowID = "attunetion-main"
    static let reminderID = "stillwater-reminder"
    static let spaceID = "stillwater-garden"

    static var immersion: ProgressiveImmersionStyle {
        if #available(visionOS 2, *) {
            .progressive(0...1, initialAmount: 0.86)
        } else {
            .progressive
        }
    }

    enum Phase { case closed, opening, open, closing }
    // Each role presents one stable value, so repeated opens bring its window forward.
    enum Home: String, Codable, Hashable { case intentions }
    enum Reminder: String, Codable, Hashable { case intention }
    enum RoomWindow {
        case home, reminder

        func open(using openWindow: OpenWindowAction) {
            switch self {
            case .home: openWindow(id: StillwaterSession.windowID, value: Home.intentions)
            case .reminder: openWindow(id: StillwaterSession.reminderID, value: Reminder.intention)
            }
        }
    }
    private(set) var phase = Phase.closed
    private var returnWindow = RoomWindow.home
    private(set) var pendingWindow: RoomWindow?
    @ObservationIgnored private var finishTransition: (() -> Void)?
    var openFailed = false
    var pendingHomeURL: URL?
    var selectedIntentionID = WidgetDataService.shared.stillwaterSelectionID {
        didSet {
            if selectedIntentionID != oldValue {
                WidgetDataService.shared.stillwaterSelectionID = selectedIntentionID
            }
        }
    }

    func replaceWindow(with target: RoomWindow, openWindow: OpenWindowAction) {
        pendingWindow = target
        target.open(using: openWindow)
    }

    func arrived(in window: RoomWindow, dismissWindow: DismissWindowAction) {
        guard pendingWindow == window else { return }
        pendingWindow = nil
        // Dismiss every restored instance of the opposite group from the destination.
        // A source-scoped dismiss can be stale after visionOS reactivates an existing window.
        dismissWindow(id: window == .home ? Self.reminderID : Self.windowID)
        let finish = finishTransition
        finishTransition = nil
        finish?()
    }

    func receivedLink(in target: RoomWindow) {
        pendingWindow = target
    }

    func start(open: OpenImmersiveSpaceAction, dismissWindow: DismissWindowAction,
               returningTo origin: RoomWindow = .home) async {
        guard phase == .closed else { return }
        phase = .opening
        returnWindow = origin
        openFailed = false
        switch await open(id: Self.spaceID) {
        case .opened:
            if phase == .opening {
                phase = .open
                // Close only the originating window once the immersive scene is ready.
                dismissWindow()
            }
        case .userCancelled:
            phase = .closed
        case .error:
            phase = .closed
            openFailed = true
        @unknown default:
            phase = .closed
            openFailed = true
        }
    }

    func leave(to destination: RoomWindow? = nil, openWindow: OpenWindowAction,
               dismissSpace: DismissImmersiveSpaceAction,
               fromRoom source: (window: RoomWindow, dismiss: DismissWindowAction)? = nil) async {
        guard phase == .open else { return }
        phase = .closing
        let target = destination ?? returnWindow
        if source?.window == target {
            await dismissSpace()
        } else {
            // Keep a live scene until visionOS has presented the destination.
            finishTransition = {
                Task { await dismissSpace() }
            }
            pendingWindow = target
            target.open(using: openWindow)
        }
    }

    func disappeared(openWindow: OpenWindowAction) {
        // The system can also end immersion through the Crown.
        if phase == .open || phase == .opening { returnWindow.open(using: openWindow) }
        phase = .closed
    }
}

/// SwiftUI can deliver a widget link to a new scene or to a room window already on screen.
struct StillwaterRoomLinks: ViewModifier {
    let window: StillwaterSession.RoomWindow
    @Environment(StillwaterSession.self) private var session
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.dismissImmersiveSpace) private var dismissSpace
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .handlesExternalEvents(
                preferring: window == .reminder ? ["dailyintentions://reminder"] : ["dailyintentions://intention", "dailyintentions://new"],
                allowing: window == .reminder ? ["dailyintentions://reminder"] : ["dailyintentions://intention", "dailyintentions://new"]
            )
            .onChange(of: session.pendingWindow == window && scenePhase == .active, initial: true) { _, ready in
                if ready { session.arrived(in: window, dismissWindow: dismissWindow) }
            }
            .onOpenURL { url in
                let target: StillwaterSession.RoomWindow
                if url.absoluteString == "dailyintentions://reminder" {
                    target = .reminder
                } else if IntentionLink(url: url) != nil {
                    session.pendingHomeURL = url
                    target = .home
                } else {
                    return
                }

                if session.phase == .open {
                    Task {
                        await session.leave(to: target, openWindow: openWindow, dismissSpace: dismissSpace,
                                            fromRoom: (window, dismissWindow))
                    }
                } else if window == target {
                    session.receivedLink(in: target)
                    if scenePhase == .active { session.arrived(in: window, dismissWindow: dismissWindow) }
                } else {
                    session.replaceWindow(with: target, openWindow: openWindow)
                }
            }
    }
}
#endif
