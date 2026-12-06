import SwiftData
import SwiftUI

struct AIIntentionGeneratorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    @ObservedObject var themeManager: AppThemeManager
    var onUsePlan: ((PersonalizedIntentionPlan) -> Void)?
    var onSelect: ((PersonalizedIntentionSuggestion) -> Void)?

    @State private var userInfo = ""
    @State private var request: String?
    @State private var plan: PersonalizedIntentionPlan?
    @State private var showingConsent = false
    @State private var resumeAfterConsent = false
    @State private var showingError = false

    private let maxInputLength = 8_000

    private var prompt: String { userInfo.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var accent: Color { themeManager.accentColor(for: colorScheme).toSwiftUIColor() }
    private var secondaryText: Color { themeManager.secondaryTextColor(for: colorScheme).toSwiftUIColor() }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground(themeManager: themeManager)

                VStack(spacing: 0) {
                    FadedScrollView(themeManager: themeManager) {
                        VStack(spacing: 16) {
                            if let plan {
                                results(plan)
                            } else {
                                promptForm
                            }
                        }
                        .padding(24)
                        .frame(maxWidth: 590)
                        .frame(maxWidth: .infinity)
                    }

                    if plan == nil {
                        generationAction
                            .padding(.horizontal, 24)
                            .padding(.vertical, 10)
                            .frame(maxWidth: 590)
                    }
                }
            }
            .navigationTitle(String(localized: "AI Generator"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
            }
            .sheet(isPresented: $showingConsent, onDismiss: finishConsent) {
                LegalConsentView(onAccept: acceptConsent, onDecline: {})
                    #if os(macOS)
                    .frame(minWidth: 360, idealWidth: 540, minHeight: 330, idealHeight: 570)
                    #endif
            }
            .alert("Could Not Generate Intentions", isPresented: $showingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
            .task(id: request) {
                guard let request else { return }
                await generateIntentions(for: request)
            }
        }
        #if os(macOS)
        .frame(minWidth: 360, idealWidth: 540, minHeight: 320, idealHeight: 550)
        #endif
    }

    private var promptForm: some View {
        Group {
            Text("Generate Personalized Intentions")
                .font(.title2.weight(.light))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text("Tell us a bit about yourself, your goals, or what you'd like to focus on, and we'll create personalized intentions for you.")
                .foregroundStyle(secondaryText)
                .multilineTextAlignment(.center)

            VStack(alignment: .trailing, spacing: 6) {
                #if os(watchOS)
                TextField("Your goals", text: $userInfo)
                    .accessibilityIdentifier("ai-intention-prompt")
                #else
                TextEditor(text: $userInfo)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 112)
                    .padding(6)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(alignment: .topLeading) {
                        if userInfo.isEmpty {
                            Text("e.g., I want to focus on health, build better relationships, and advance in my career...")
                                .foregroundStyle(secondaryText)
                                .padding(12)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityLabel(Text("Your goals"))
                    .accessibilityIdentifier("ai-intention-prompt")
                #endif
                if prompt.utf16.count > maxInputLength {
                    Text("\(prompt.utf16.count)/\(maxInputLength)")
                        .font(.caption)
                        .foregroundStyle(Color.red)
                }
            }
            .disabled(request != nil)

        }
    }

    @ViewBuilder private var generationAction: some View {
        if request != nil {
            ProgressView()
                .tint(accent)
                .accessibilityLabel(Text("Generate Intentions"))
        } else {
            PrimaryButton("Generate Intentions", themeManager: themeManager, action: beginRequest)
                .disabled(prompt.isEmpty || prompt.utf16.count > maxInputLength)
                .accessibilityIdentifier("generate-intentions")
        }
    }

    private func results(_ plan: PersonalizedIntentionPlan) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Suggestions")
                .font(.title2.weight(.light))
                .accessibilityAddTraits(.isHeader)

            if let onSelect {
                ForEach([plan.daily, plan.weekly, plan.monthly] + plan.otherDailyIdeas) { suggestion in
                    Button {
                        do {
                            try ConsentManager.shared.requireConsent(modelContext: modelContext)
                            onSelect(suggestion)
                        } catch {
                            self.plan = nil
                            showingError = true
                        }
                    } label: {
                        HStack {
                            suggestionText(suggestion)
                            Spacer(minLength: 12)
                            Image(systemName: "chevron.forward")
                                .foregroundStyle(accent)
                                .accessibilityHidden(true)
                        }
                        .padding(12)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("ai-idea-\(suggestion.id)")
                }
            } else {
                ForEach([plan.monthly, plan.weekly, plan.daily]) { suggestion in
                    suggestionText(suggestion)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
                PrimaryButton("Continue", themeManager: themeManager) {
                    do {
                        try ConsentManager.shared.requireConsent(modelContext: modelContext)
                        onUsePlan?(plan)
                        dismiss()
                    } catch {
                        self.plan = nil
                        showingError = true
                    }
                }
            }

            Button("Back") { self.plan = nil }
        }
    }

    private func suggestionText(_ suggestion: PersonalizedIntentionSuggestion) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(suggestion.scope.displayName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(secondaryText)
            Text(verbatim: suggestion.text)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.leading)
    }

    private func beginRequest() {
        guard request == nil, !prompt.isEmpty, prompt.utf16.count <= maxInputLength else { return }
        guard ConsentManager.shared.hasAcceptedTerms(modelContext: modelContext) else {
            showingConsent = true
            return
        }
        request = prompt
    }

    private func acceptConsent() {
        do {
            try ConsentManager.shared.acceptTerms(modelContext: modelContext)
            resumeAfterConsent = true
        } catch {
            showingError = true
        }
    }

    private func finishConsent() {
        guard resumeAfterConsent else { return }
        resumeAfterConsent = false
        beginRequest()
    }

    private func generateIntentions(for prompt: String) async {
        defer { request = nil }
        do {
            let response = try await APIClient.shared.generateWeeklyIntentions(
                userInfo: prompt, weekStartDate: Date(), modelContext: modelContext
            )
            try Task.checkCancellation()
            plan = try PersonalizedIntentionPlan(response: response)
        } catch {
            guard !Task.isCancelled else { return }
            showingError = true
        }
    }
}
