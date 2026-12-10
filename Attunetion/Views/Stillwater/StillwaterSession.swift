#if os(visionOS)
import SwiftUI
import UIKit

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
    enum RoomWindow: String {
        case home, reminder

        var links: Set<String> {
            self == .home ? ["dailyintentions://intention", "dailyintentions://new"] : ["dailyintentions://reminder"]
        }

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
    private(set) var transientFocusText: String?
    var pendingHomeURL: URL?
    var selectedIntentionID = WidgetDataService.shared.stillwaterSelectionID {
        didSet {
            if selectedIntentionID != oldValue {
                WidgetDataService.shared.stillwaterSelectionID = selectedIntentionID
            }
        }
    }

    @ObservationIgnored private var visibleRoom: [RoomWindow: String] = [:]
    private static let roleKey = "com.nathanfennel.Attunetion.stillwaterRoom"

    /// An icon launch can create an additional default WindowGroup while visionOS is
    /// restoring the very same role. Keep its existing position and retire the duplicate.
    func register(_ scene: UIWindowScene, as room: RoomWindow) {
        let identity = scene.session.persistentIdentifier
        if scene.session.userInfo?[Self.roleKey] as? String != room.rawValue {
            var info = scene.session.userInfo ?? [:]
            info[Self.roleKey] = room.rawValue
            scene.session.userInfo = info
        }
        guard scene.activationState == .foregroundActive else { return }
        let live = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.filter {
            $0.activationState == .foregroundActive && $0.session.userInfo?[Self.roleKey] as? String == room.rawValue
        }
        if let existing = visibleRoom[room], existing != identity,
           live.contains(where: { $0.session.persistentIdentifier == existing }) {
            UIApplication.shared.requestSceneSessionDestruction(scene.session, options: nil)
        } else {
            visibleRoom[room] = identity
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
               returningTo origin: RoomWindow = .home, focusText: String? = nil) async {
        guard phase == .closed else { return }
        phase = .opening
        returnWindow = origin
        transientFocusText = focusText
        openFailed = false
        switch await open(id: Self.spaceID) {
        case .opened:
            if phase == .opening {
                phase = .open
                // Close only the originating window once the immersive scene is ready.
                dismissWindow()
            }
        case .userCancelled:
            transientFocusText = nil
            phase = .closed
        case .error:
            transientFocusText = nil
            phase = .closed
            openFailed = true
        @unknown default:
            transientFocusText = nil
            phase = .closed
            openFailed = true
        }
    }

    func leave(to destination: RoomWindow? = nil, openWindow: OpenWindowAction,
               dismissSpace: DismissImmersiveSpaceAction,
               fromRoom source: RoomWindow? = nil) async {
        guard phase == .open else { return }
        phase = .closing
        let target = destination ?? returnWindow
        if source == target {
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
        transientFocusText = nil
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
            .background {
                StillwaterSceneIdentity(room: window, phase: scenePhase, session: session)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
            .handlesExternalEvents(preferring: window.links, allowing: window.links)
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
                                            fromRoom: window)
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
/// Capture only the UIWindowScene hosting this specific room. Other application
/// windows and the immersive space never participate in duplicate reconciliation.
private struct StillwaterSceneIdentity: UIViewRepresentable {
    let room: StillwaterSession.RoomWindow
    let phase: ScenePhase
    let session: StillwaterSession

    final class Marker: UIView {
        var attach: ((UIWindowScene) -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let scene = window?.windowScene { attach?(scene) }
        }
    }

    func makeUIView(context: Context) -> Marker {
        let view = Marker()
        view.isUserInteractionEnabled = false
        view.attach = { session.register($0, as: room) }
        return view
    }

    func updateUIView(_ view: Marker, context: Context) {
        if phase == .active, let scene = view.window?.windowScene {
            session.register(scene, as: room)
        }
    }
}
#endif
