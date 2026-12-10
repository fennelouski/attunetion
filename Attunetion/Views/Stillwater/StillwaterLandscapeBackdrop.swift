#if os(visionOS) || os(macOS) || os(iOS)
import SwiftUI

struct StillwaterLandscapeBackdrop: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                StillwaterInk.shore
                Image(decorative: "StillwaterLandscape")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
                LinearGradient(stops: [
                    .init(color: StillwaterInk.shore.opacity(0.82), location: 0),
                    .init(color: StillwaterInk.shore.opacity(0.56), location: 0.34),
                    .init(color: .clear, location: 0.76)
                ], startPoint: .leading, endPoint: .trailing)
                LinearGradient(stops: [
                    .init(color: .clear, location: 0.67),
                    .init(color: StillwaterInk.shore.opacity(0.32), location: 0.88),
                    .init(color: StillwaterInk.shore, location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

enum StillwaterInk {
    static let shore = Color(red: 0.038, green: 0.104, blue: 0.113)
    static let paper = Color(red: 0.979, green: 0.965, blue: 0.913)
    static let secondary = Color(red: 0.735, green: 0.806, blue: 0.786)
    static let gold = Color(red: 0.94, green: 0.832, blue: 0.657)
}

extension IntentionScope {
    var stillwaterSymbol: String {
        switch self {
        case .day: "sun.max"
        case .week: "moon.stars"
        case .month: "moonphase.waxing.crescent"
        case .season: "leaf"
        case .year: "tree"
        }
    }
}
#endif
