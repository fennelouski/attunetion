import SwiftUI

/// A bounded crop keeps the moon in view even on narrow cards.
struct StillwaterArtwork: View {
    var body: some View {
        GeometryReader { geometry in
            // The moon sits at 73.5% of the 2021 x 778 composition.
            let size = geometry.size
            let width = max(size.width, size.height * 2021 / 778)
            let crop = min(width - size.width, width * 0.735 - size.width * 0.63)
            Image(decorative: "StillwaterLandscape")
                .resizable()
                .scaledToFill()
                .frame(width: width, height: size.height)
                .offset(x: (width - size.width) / 2 - crop)
                .frame(width: size.width, height: size.height)
                .clipped()
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

#if os(visionOS) || os(macOS) || os(iOS)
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

#endif

enum StillwaterInk {
    static let shore = Color(red: 0.038, green: 0.104, blue: 0.113)
    static let paper = Color(red: 0.979, green: 0.965, blue: 0.913)
    static let secondary = Color(red: 0.735, green: 0.806, blue: 0.786)
    static let gold = Color(red: 0.94, green: 0.832, blue: 0.657)
}

extension IntentionScope {
    var currentTitle: String {
        switch self {
        case .day: String(localized: "Today")
        case .week: String(localized: "This Week")
        case .month: String(localized: "This Month")
        case .season: String(localized: "This Season")
        case .year: String(localized: "This Year")
        }
    }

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
