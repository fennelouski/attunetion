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
    @ScaledMetric(relativeTo: .largeTitle) private var intentionTextSize = 34.0
    @Environment(\.colorScheme) var colorScheme
    @EnvironmentObject var themeManager: AppThemeManager
    let intention: Intention
    var viewModel: IntentionsViewModel
    @Environment(\.dismiss) private var dismiss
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
    
    private var scopeColor: Color {
        let accent = themeManager.accentColor(for: colorScheme).toSwiftUIColor()
        switch intention.scope {
        case .day: return accent.opacity(0.8)
        case .week: return accent.opacity(0.9)
        case .month: return accent
        case .season: return accent.opacity(0.7)
        case .year: return accent.opacity(0.6)
        }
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
            VStack(alignment: .leading, spacing: 24) {
                // Main intention card
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Button {
                            showingEdit = true
                        } label: {
                            Text(intention.scope.displayName)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(themeManager.buttonTextColor(for: colorScheme).toSwiftUIColor())
                                .padding(.horizontal, 12)
                                .frame(minHeight: 44)
                                .background(scopeColor, in: .capsule)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Edit intention schedule")

                        if intention.aiGenerated {
                            HStack(spacing: 4) {
                                Image(systemName: "target")
                                    .font(.system(size: 10, weight: .medium))
                                Text("Suggested")
                            }
                            .font(.system(size: 11, weight: .medium, design: .default))
                            .foregroundColor(themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(themeManager.accentColor(for: colorScheme).toSwiftUIColor().opacity(0.15))
                            )
                        }
                    }
                    
                    Button(action: openFocus) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(intention.text)
                                .font(.system(size: intentionTextSize, weight: .light, design: FontOption.option(for: intention.customFont)?.design ?? .serif))
                                .foregroundColor(theme?.textColorValue ?? themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                            Label("Focus in Stillwater", systemImage: "water.waves")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(theme?.textColorValue ?? themeManager.accentColor(for: colorScheme).toSwiftUIColor())
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    #if !os(watchOS)
                    .buttonStyle(StillwaterPressStyle())
                    #else
                    .buttonStyle(.plain)
                    #endif
                    .accessibilityIdentifier("intention-enter-focus")

                    Button {
                        showingEdit = true
                    } label: {
                        Label(dateString, systemImage: "calendar")
                            .font(.subheadline)
                            .foregroundColor(theme?.textColorValue ?? themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                            .frame(minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edit intention date")

                    if let quote = intention.quote {
                        Divider()
                            .background(theme?.textColorValue.opacity(0.3) ?? themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor().opacity(0.2))
                            .padding(.vertical, 8)
                        
                        Button {
                            metadataSelection = .init(title: String(localized: "Quote"), value: quote)
                        } label: {
                            Text(quote)
                                .font(.title3.weight(.light))
                                .italic()
                                .foregroundColor(theme?.textColorValue.opacity(0.9) ?? themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor())
                                .padding(.top, 4)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Read the quote")

                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    Group {
                        if let theme = theme, theme.hasBackgroundImage, let urlString = theme.backgroundImageURL, let url = URL(string: urlString) {
                            ZStack {
                                AsyncImage(url: url) { phase in
                                    switch phase {
                                    case .success(let image):
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                    case .failure, .empty:
                                        LinearGradient(
                                            gradient: Gradient(colors: [theme.backgroundColorValue, theme.accentColorValue]),
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    @unknown default:
                                        LinearGradient(
                                            gradient: Gradient(colors: [theme.backgroundColorValue, theme.accentColorValue]),
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    }
                                }
                                Color.black.opacity(0.35)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else if let theme = theme {
                            LinearGradient(
                                gradient: Gradient(colors: [theme.backgroundColorValue, theme.accentColorValue]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        } else {
                            colorScheme == .dark
                                ? themeManager.currentTheme.darkSecondaryButtonBackground.toSwiftUIColor().opacity(0.4)
                                : Color.white.opacity(0.6)
                        }
                    }
                )
                .cornerRadius(16)
                .overlay(
                    Group {
                        if let theme = theme, theme.hasBackgroundImage, let attribution = theme.attributionText, !attribution.isEmpty {
                            VStack {
                                Spacer()
                                HStack {
                                    if let attrURL = theme.attributionURL, let linkURL = URL(string: attrURL) {
                                        Link(attribution, destination: linkURL)
                                            .font(.system(size: 10, weight: .regular, design: .default))
                                            .foregroundColor(theme.textColorValue.opacity(0.9))
                                    } else {
                                        Text(attribution)
                                            .font(.system(size: 10, weight: .regular, design: .default))
                                            .foregroundColor(theme.textColorValue.opacity(0.9))
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.bottom, 8)
                            }
                        }
                    },
                    alignment: .bottom
                )
                
                // Metadata section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Details")
                        .font(.system(size: 20, weight: .light, design: .default))
                        .foregroundColor(themeManager.primaryTextColor(for: colorScheme).toSwiftUIColor())
                    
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
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            colorScheme == .dark
                                ? themeManager.currentTheme.darkSecondaryButtonBackground.toSwiftUIColor().opacity(0.4)
                                : Color.white.opacity(0.6)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(
                            themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor().opacity(0.1),
                            lineWidth: 1
                        )
                )
                
                // Actions
                VStack(spacing: 12) {
                    #if os(iOS) || os(macOS)
                    SendIntentionToWidgetsButton(intention: intention)
                    #endif
                    PrimaryButton("Edit Intention", themeManager: themeManager) {
                        showingEdit = true
                    }
                    
                    if intention.aiGenerated {
                        SecondaryButton("Give Feedback", themeManager: themeManager) {
                            showingFeedback = true
                        }
                    }
                    
                    SecondaryButton("Share", themeManager: themeManager) {
                        shareIntention()
                    }
                }
            }
            .padding()
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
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
        .onChange(of: viewModel.intentions) { oldValue, newValue in
            // If the intention was deleted, dismiss the detail view
            if !newValue.contains(where: { $0.id == intention.id }) {
                dismiss()
            }
        }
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
        .accessibilityElement(children: .combine)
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
