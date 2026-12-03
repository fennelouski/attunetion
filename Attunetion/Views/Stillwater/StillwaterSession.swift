#if os(visionOS)
import SwiftUI

@MainActor
@Observable
final class StillwaterSession {
    static let windowID = "attunetion-main"
    static let spaceID = "stillwater-garden"

    static var immersion: ProgressiveImmersionStyle {
        if #available(visionOS 2, *) {
            .progressive(0.12...1, initialAmount: 0.86)
        } else {
            .progressive
        }
    }

    enum Phase { case closed, opening, open, closing }
    private(set) var phase = Phase.closed
    var openFailed = false
    var selectedIntentionID: UUID?
    private(set) var focusText: String?

    func start(intention: Intention?, open: OpenImmersiveSpaceAction, dismissWindow: DismissWindowAction) async {
        guard phase == .closed else { return }
        phase = .opening
        focusText = intention?.text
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

    func leave(openWindow: OpenWindowAction, dismissSpace: DismissImmersiveSpaceAction) async {
        guard phase == .open else { return }
        phase = .closing
        openWindow(id: Self.windowID)
        await dismissSpace()
    }

    func disappeared(openWindow: OpenWindowAction) {
        // The system can also end immersion through the Crown.
        if phase == .open || phase == .opening { openWindow(id: Self.windowID) }
        phase = .closed
        focusText = nil
    }
}
#endif
