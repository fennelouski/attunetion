import SwiftUI
import WidgetKit
struct MediumWidgetView: View {
    var entry: IntentionWidgetProvider.Entry
    var body: some View { IntentionEditorialWidget(entry: entry, size: .medium) }
}
