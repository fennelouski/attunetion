#if os(visionOS) || os(macOS)
import AVFAudio
import Observation
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The user's sound choice survives a temporary scene or system interruption.
@MainActor
@Observable
final class StillwaterSound {
    private(set) var enabled = false
    private let ownerID = UUID()
    private var playRequest: UUID?
    private static var lastChange: Task<Void, Never>?
    private var fadeTask: Task<Void, Never>?
    private var sceneActive = true
    private var interrupted = false

    func toggle() {
        enabled.toggle()
        if enabled {
            startIfReady()
        } else {
            stop(fading: true)
        }
    }

    func setSceneActive(_ active: Bool) {
        sceneActive = active
        if active {
            startIfReady()
        } else {
            stop(fading: false)
        }
    }

    func close() {
        enabled = false
        sceneActive = false
        stop(fading: false)
    }

    #if os(visionOS)
    func handleInterruption(_ notification: Notification) {
        guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let phase = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        switch phase {
        case .began:
            interrupted = true
            stop(fading: false)
        case .ended:
            guard interrupted else { return }
            interrupted = false
            let rawOptions = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            if AVAudioSession.InterruptionOptions(rawValue: rawOptions).contains(.shouldResume) {
                startIfReady()
            } else {
                enabled = false
            }
        @unknown default:
            break
        }
    }
    #endif

    private func startIfReady() {
        guard enabled, sceneActive, !interrupted, playRequest == nil else { return }
        fadeTask?.cancel()
        fadeTask = nil
        let request = UUID()
        playRequest = request
        let id = ownerID
        Self.enqueue { [weak self] in
            guard self?.playRequest == request else { return }
            let started = await LakeAudioOutput.shared.play(for: id) {
                self?.playRequest == request
            }
            if !started, self?.playRequest == request {
                self?.playRequest = nil
                self?.enabled = false
            }
        }
    }

    private func stop(fading: Bool) {
        playRequest = nil
        fadeTask?.cancel()
        fadeTask = nil
        let id = ownerID
        guard fading else {
            Self.enqueue { await LakeAudioOutput.shared.release(for: id) }
            return
        }
        Self.enqueue { await LakeAudioOutput.shared.fade(for: id) }
        fadeTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(460))
            guard !Task.isCancelled else { return }
            self?.fadeTask = nil
            Self.enqueue { await LakeAudioOutput.shared.release(for: id) }
        }
    }

    /// Preserve the user's order through suspension points, including when one garden
    /// closes while the next is opening. Only the currently owning scene can release audio.
    private static func enqueue(_ operation: @escaping @MainActor () async -> Void) {
        let previous = lastChange
        lastChange = Task {
            await previous?.value
            await operation()
        }
    }
}

/// AVAudioPlayer.play() can negotiate an audio session internally. The player, its
/// session, and every physical audio operation therefore share this background actor.
private actor LakeAudioOutput {
    static let shared = LakeAudioOutput()
    private var owner: UUID?
    private var player: AVAudioPlayer?

    func play(for id: UUID, stillWanted: @MainActor @Sendable () -> Bool) async -> Bool {
        if owner != id {
            if owner == nil {
                #if os(visionOS)
                guard await changeActivation(true) else { return false }
                #endif
            } else {
                player?.stop()
                player = nil
            }
            owner = id
        }

        if player == nil {
            guard let data = NSDataAsset(name: "StillwaterLake")?.data,
                  let loop = try? AVAudioPlayer(data: data) else {
                await release(for: id)
                return false
            }
            loop.numberOfLoops = -1
            loop.volume = 0
            player = loop
        }
        guard await stillWanted(), let player, player.isPlaying || player.play() else {
            await release(for: id)
            return false
        }
        player.setVolume(0.55, fadeDuration: 1.1)
        return true
    }

    func fade(for id: UUID) {
        guard owner == id else { return }
        player?.setVolume(0, fadeDuration: 0.45)
    }

    func release(for id: UUID) async {
        guard owner == id else { return }
        player?.stop()
        player = nil
        #if os(visionOS)
        _ = await changeActivation(false)
        #endif
        owner = nil
    }

    #if os(visionOS)
    /// Session configuration can block while the system negotiates an audio route.
    private func changeActivation(_ active: Bool) async -> Bool {
        let session = AVAudioSession.sharedInstance()
        do {
            if active {
                try session.setCategory(.ambient, mode: .default)
                if #available(visionOS 27, *) {
                    return try await session.activate(options: [])
                }
                try session.setActive(true)
            } else {
                if #available(visionOS 27, *) {
                    return try await session.deactivate(options: [.notifyOthersOnDeactivation])
                }
                try session.setActive(false, options: .notifyOthersOnDeactivation)
            }
            return true
        } catch {
            return false
        }
    }
    #endif
}
#endif
