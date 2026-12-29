import SwiftUI
import WidgetKit
struct LargeWidgetView: View {
    var entry: IntentionWidgetProvider.Entry
    var body: some View { IntentionEditorialWidget(entry: entry, size: .large) }
}
