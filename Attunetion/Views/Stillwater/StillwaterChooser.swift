#if os(visionOS) || os(macOS)
import SwiftUI

struct StillwaterChooser: View {
    let intentions: [Intention]
    let selectedID: UUID?
    let select: (UUID?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var matches: [Intention] {
        search.isEmpty ? intentions : intentions.filter { $0.text.localizedStandardContains(search) }
    }

    var body: some View {
        NavigationStack {
            List {
                if search.isEmpty {
                    Button {
                        select(nil)
                    } label: {
                        HStack {
                            Label {
                                Text("Follow current intention", tableName: "Stillwater")
                            } icon: {
                                Image(systemName: "calendar")
                            }
                            Spacer()
                            if selectedID == nil { Image(systemName: "checkmark") }
                        }
                    }
                    .accessibilityAddTraits(selectedID == nil ? .isSelected : [])
                    .accessibilityIdentifier("stillwater-follow-current")
                }
                ForEach(matches, id: \.id) { intention in
                    Button {
                        select(intention.id)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 8) {
                                    Text(verbatim: intention.scope.displayName)
                                    Text(intention.date, format: .dateTime.year().month().day())
                                }
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                Text(verbatim: intention.text)
                            }
                            Spacer()
                            if intention.id == selectedID {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                    .accessibilityAddTraits(intention.id == selectedID ? .isSelected : [])
                    .accessibilityIdentifier("stillwater-choice-\(intention.id.uuidString)")
                }
            }
            .overlay {
                if !search.isEmpty && matches.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
            .searchable(text: $search, prompt: Text("Search intentions..."))
            .navigationTitle(String(localized: "Choose an intention", table: "Stillwater"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
#endif
