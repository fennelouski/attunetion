import SwiftData
import SwiftUI
import WidgetKit

/// WidgetCenter can confirm configured instances on this device only. An
/// unverified configuration (including a query failure) is never shown as available.
struct SendIntentionToWidgetsButton: View {
    let intention: Intention
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var available = false
    @State private var sending = false
    @State private var result: Result?

    private enum Result { case queued, unavailable, failed }

    private func hasConfiguredWidgets() async -> Bool {
        #if os(watchOS)
        return false
        #else
        if #available(visionOS 26, *) {
            return await withCheckedContinuation { continuation in
                WidgetCenter.shared.getCurrentConfigurations { result in
                    let configured = (try? result.get())?.contains { $0.kind == "IntentionWidget" } ?? false
                    continuation.resume(returning: configured)
                }
            }
        }
        return false
        #endif
    }

    var body: some View {
        Group {
            if available {
                Button {
                    sending = true
                    Task { @MainActor in
                        defer { sending = false }
                        guard await hasConfiguredWidgets() else {
                            available = false
                            result = .unavailable
                            return
                        }
                        let data = WidgetDataService.shared
                        let record = data.sentWidgetRecord(for: intention, modelContext: modelContext)
                        guard data.saveSentIntention(record) else {
                            result = .failed
                            return
                        }
                        if #available(visionOS 26, *) {
                            WidgetCenter.shared.reloadTimelines(ofKind: "IntentionWidget")
                        }
                        result = .queued
                    }
                } label: {
                    if result == .queued {
                        Label("Widget update requested", systemImage: "checkmark")
                    } else {
                        Label("Send to widgets", systemImage: "square.grid.2x2")
                    }
                }
                .disabled(sending)
                .accessibilityIdentifier("send-intention-to-widgets")
                .accessibilityHint("Updates Attunetion widgets on this device.")
            }
            if result == .failed {
                Text("Couldn’t update widgets. Try again.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            let confirmed = await hasConfiguredWidgets()
            if !Task.isCancelled { available = confirmed }
        }
    }
}
