#if os(visionOS)
import SwiftUI
import WidgetKit

/// A paper reminder for the wall or desk. At a distance, the intention takes the whole face.
struct SpatialPosterWidgetView: View {
    let entry: IntentionWidgetEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.levelOfDetail) private var detail
    @Environment(\.widgetRenderingMode) private var rendering

    private var spacious: Bool { family == .systemExtraLargePortrait || family == .systemLarge }
    private let ink = Color(red: 0.10, green: 0.20, blue: 0.18)
    private let moss = Color(red: 0.28, green: 0.37, blue: 0.28)

    var body: some View {
        VStack(alignment: .leading, spacing: spacious ? 14 : 6) {
            if let focus = entry.intention {
                if detail != .simplified, let scope = IntentionScope(rawValue: focus.scope) {
                    HStack(spacing: 6) {
                        Image(systemName: "leaf")
                            .accessibilityHidden(true)
                        Text(verbatim: scope.displayName)
                    }
                    .font(spacious ? .headline : .caption.weight(.semibold))
                    .foregroundStyle(rendering == .fullColor ? moss : .primary)
                    .widgetAccentable()
                }
                Spacer(minLength: 0)
                Text(verbatim: focus.text)
                    .font(.system(size: typeSize, weight: .medium, design: .serif))
                    .minimumScaleFactor(0.76)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                if detail != .simplified, family != .systemSmall, let scope = IntentionScope(rawValue: focus.scope) {
                    Text(verbatim: scope == .day
                         ? focus.scopeDate.formatted(date: .abbreviated, time: .omitted)
                         : scope.dateRangeLabel(for: focus.scopeDate))
                        .font(spacious ? .subheadline : .caption)
                }
            } else {
                Spacer(minLength: 0)
                Image(systemName: "leaf")
                    .font(spacious ? .title : .headline)
                    .widgetAccentable()
                    .accessibilityHidden(true)
                Text("No intention set")
                    .font(.system(size: typeSize, weight: .medium, design: .serif))
                if detail != .simplified {
                    Text("Choose or create an intention")
                        .font(spacious ? .body : .caption)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(spacious ? 14 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .foregroundStyle(rendering == .fullColor ? ink : .primary)
        .accessibilityElement(children: .combine)
        .widgetURL(URL(string: "dailyintentions://reminder"))
        .containerBackground(for: .widget) {
            ZStack(alignment: .bottom) {
                Color(red: 0.93, green: 0.92, blue: 0.85)
                if spacious, detail != .simplified {
                    PaperShore()
                        .stroke(moss.opacity(0.19), lineWidth: 0.8)
                        .frame(height: family == .systemExtraLargePortrait ? 72 : 39)
                }
            }
        }
    }

    private var typeSize: CGFloat {
        let near: CGFloat
        switch family {
        case .systemExtraLargePortrait: near = 41
        case .systemLarge: near = 31
        case .systemMedium: near = 23
        default: near = 19
        }
        return detail == .simplified ? near * 1.20 : near
    }
}

private struct PaperShore: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for row in 0..<4 {
            let rise = CGFloat(row) * rect.height * 0.15
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY + rise))
            path.addQuadCurve(to: CGPoint(x: rect.width * 0.57, y: rect.height * 0.61 + rise),
                              control: CGPoint(x: rect.width * 0.27, y: rect.height * 0.87 + rise))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.height * 0.19 + rise),
                              control: CGPoint(x: rect.width * 0.84, y: rect.height * 0.20 + rise))
        }
        return path
    }
}
#endif
