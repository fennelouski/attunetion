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
    // Value-based window presentation brings an existing reminder to the front.
    enum Reminder: String, Codable, Hashable { case intention }
    enum RoomWindow {
        case home, reminder

        func open(using openWindow: OpenWindowAction) {
            switch self {
            case .home: openWindow(id: StillwaterSession.windowID)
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

    func showReminder(openWindow: OpenWindowAction, dismissWindow: DismissWindowAction) {
        replaceWindow(with: .reminder, openWindow: openWindow, dismissWindow: dismissWindow)
    }

    func showHome(openWindow: OpenWindowAction, dismissWindow: DismissWindowAction) {
        replaceWindow(with: .home, openWindow: openWindow, dismissWindow: dismissWindow)
    }

    private func replaceWindow(with target: RoomWindow, openWindow: OpenWindowAction, dismissWindow: DismissWindowAction) {
        guard pendingWindow != target else { return }
        finishTransition = { dismissWindow() }
        pendingWindow = target
        target.open(using: openWindow)
    }

    func arrived(in window: RoomWindow) {
        guard pendingWindow == window else { return }
        // visionOS ignores a request to dismiss the last window while its replacement is opening.
        pendingWindow = nil
        let close = finishTransition
        finishTransition = nil
        close?()
    }

    func receivedLink(in target: RoomWindow, dismissWindow: DismissWindowAction) {
        // The system can create the destination directly for a cold or warm widget link.
        // Close the other surface only once this one is ready.
        if pendingWindow == nil {
            finishTransition = {
                if target == .reminder {
                    dismissWindow(id: Self.windowID)
                } else {
                    dismissWindow(id: Self.reminderID, value: Reminder.intention)
                }
            }
            pendingWindow = target
        }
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
                source?.dismiss()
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
                allowing: ["*"]
            )
            .onChange(of: session.pendingWindow == window && scenePhase == .active, initial: true) { _, ready in
                if ready { session.arrived(in: window) }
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
                    session.receivedLink(in: target, dismissWindow: dismissWindow)
                } else {
                    switch target {
                    case .home: session.showHome(openWindow: openWindow, dismissWindow: dismissWindow)
                    case .reminder: session.showReminder(openWindow: openWindow, dismissWindow: dismissWindow)
                    }
                }
            }
    }
}
#endif
