//
//  IntentionDetailView.swift
//  Attunetion
//
//  Created by Nathan Fennel on 12/2/25.
//

import SwiftUI
import SwiftData
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct IntentionDetailView: View {
    @Environment(\.colorScheme) var colorScheme
    @EnvironmentObject var themeManager: AppThemeManager
    let intention: Intention
    var viewModel: IntentionsViewModel
    @Environment(\.modelContext) private var modelContext
    @State private var showingEdit = false
    @State private var showingFeedback = false
    @State private var focused = false
    @State private var metadataSelection: DetailMetadata?
    #if os(visionOS)
    @Environment(StillwaterSession.self) private var stillwater
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissWindow) private var dismissWindow
    #endif

    private struct DetailMetadata: Identifiable {
        let title: String
        let value: String
        var id: String { title }
    }
    
    private var theme: IntentionTheme? {
        viewModel.getTheme(for: intention)
    }
    
    private var dateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        return formatter.string(from: intention.date)
    }
    
    private var createdDateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: intention.createdAt)
    }
    
    private var updatedDateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: intention.updatedAt)
    }
    
    var body: some View {
        ZStack {
            AppBackground(themeManager: themeManager)
            
            FadedScrollView(themeManager: themeManager) {
                VStack(alignment: .leading, spacing: 20) {
                    IntentionCard(text: intention.text, scope: intention.scope, date: intention.date,
                                  theme: theme, font: intention.customFont, quote: intention.quote,
                                  suggested: intention.aiGenerated, openFocus: openFocus,
                                  editSchedule: { showingEdit = true },
                                  readQuote: { metadataSelection = .init(title: String(localized: "Quote"), value: $0) })

                    #if os(iOS) || os(macOS)
                    SendIntentionToWidgetsButton(intention: intention)
                    #endif

                    PrimaryButton("Edit Intention", themeManager: themeManager) { showingEdit = true }
                    SecondaryButton("Share", themeManager: themeManager, action: shareIntention)
                    if intention.aiGenerated {
                        SecondaryButton("Give Feedback", themeManager: themeManager) { showingFeedback = true }
                    }

                    #if os(watchOS)
                    metadata
                    #else
                    DisclosureGroup("Details") { metadata }
                        .padding(.horizontal, 8)
                        .frame(minHeight: 44)
                        .tint(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        .accessibilityIdentifier("intention-details")
                    #endif
                }
                .frame(maxWidth: 620)
                .padding(20)
            }
        }
        .navigationTitle("Intention")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        #if os(iOS)
        .fullScreenCover(isPresented: $focused) { IntentionStillwaterRoom(intention: intention) }
        #elseif os(macOS) || os(visionOS)
        .sheet(isPresented: $focused) { IntentionStillwaterRoom(intention: intention) }
        #endif
        .sheet(item: $metadataSelection) { detail in
            NavigationStack {
                ScrollView {
                    Text(detail.value)
                        .font(.title3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(24)
                        #if !os(watchOS)
                        .textSelection(.enabled)
                        #endif
                }
                .navigationTitle(detail.title)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { metadataSelection = nil } } }
            }
            #if os(macOS)
            .frame(minWidth: 350, minHeight: 240)
            #endif
        }
        .sheet(isPresented: $showingEdit) {
            EditIntentionView(intention: intention, viewModel: viewModel)
        }
        .sheet(isPresented: $showingFeedback) {
            IntentionFeedbackView(intention: intention, isPresented: $showingFeedback, modelContext: modelContext)
        }
        #if os(iOS) || os(macOS) || os(visionOS)
        .sheet(isPresented: $showingShareSheet) {
            ShareSheet(activityItems: [shareText])
        }
        #endif
    }

    private var metadata: some View {
        VStack(alignment: .leading, spacing: 12) {
            metadataRow("Created", value: createdDateString) {
                metadataSelection = .init(title: String(localized: "Created"), value: createdDateString)
            }

            if intention.updatedAt != intention.createdAt {
                metadataRow("Updated", value: updatedDateString) {
                    metadataSelection = .init(title: String(localized: "Updated"), value: updatedDateString)
                }
            }

            if let theme = theme {
                metadataRow("Theme", value: theme.name) { showingEdit = true }
            }

            if let font = FontOption.option(for: intention.customFont) {
                metadataRow("Font", value: font.name) { showingEdit = true }
            }
        }
        .padding(.vertical, 14)
    }
    
    private func metadataRow(_ label: LocalizedStringKey, value: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                DetailRow(label: label, value: value, themeManager: themeManager)
                Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).accessibilityHidden(true)
            }
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func openFocus() {
        #if os(visionOS)
        Task {
            await stillwater.start(open: openImmersiveSpace, dismissWindow: dismissWindow, focusText: intention.text)
            if stillwater.phase == .closed { focused = true }
        }
        #elseif os(iOS) || os(macOS)
        focused = true
        #else
        metadataSelection = .init(title: String(localized: "Intention"), value: intention.text)
        #endif
    }

    @State private var showingShareSheet = false
    
    private func shareIntention() {
        #if os(iOS) || os(visionOS)
        showingShareSheet = true
        #elseif os(macOS)
        let text = "\(intention.text)\n\n\(intention.scope.displayName) • \(dateString)"
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        #elseif os(watchOS)
        // watchOS: Copy to pasteboard or use other sharing mechanism
        // For now, just log - watchOS sharing would typically be handled via Handoff or other mechanisms
        print("Share on watchOS: \(shareText)")
        #endif
    }
    
    private var shareText: String {
        "\(intention.text)\n\n\(intention.scope.displayName) • \(dateString)"
    }
}

private struct DetailRow: View {
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ObservedObject var themeManager: AppThemeManager
    let label: LocalizedStringKey
    let value: String
    
    init(label: LocalizedStringKey, value: String, themeManager: AppThemeManager) {
        self.label = label
        self.value = value
        self.themeManager = themeManager
    }
    
    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                title
                detail
            }
        } else {
            HStack(alignment: .firstTextBaseline) {
                title
                Spacer(minLength: 12)
                detail.multilineTextAlignment(.trailing)
            }
        }
    }

    private var title: some View {
        Text(label)
            .font(.subheadline)
            .foregroundColor(themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
    }

    private var detail: some View {
        Text(verbatim: value)
            .font(.subheadline)
            .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
            .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview {
    let container = try! ModelContainer(for: Intention.self, IntentionTheme.self, UserPreferences.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let context = container.mainContext
    let intention = Intention(text: "Focus on health and wellness", scope: .week, date: Date())
    let viewModel = IntentionsViewModel(modelContext: context)
    NavigationStack {
        IntentionDetailView(intention: intention, viewModel: viewModel)
    }
    .modelContainer(container)
}
