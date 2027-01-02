import Foundation

// Shared route parser for widgets and the one public, nonpersonal entry point.
// A malformed or unrelated URL leaves the app's navigation unchanged.
enum IntentionLink: Equatable {
    case new
    case existing(UUID)

    static let publicHost = "attunetion.nathanfennel.com"
    static let publicPath = "/start.html"

    init?(url: URL) {
        guard url.user == nil, url.password == nil, url.port == nil else { return nil }
        if url.scheme?.lowercased() == "https" {
            guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  parts.percentEncodedHost?.lowercased() == Self.publicHost,
                  parts.percentEncodedPath == Self.publicPath,
                  parts.percentEncodedQuery?.isEmpty != false,
                  parts.percentEncodedFragment?.isEmpty != false else { return nil }
            self = .new
            return
        }
        // Preserve the installed private widget links; never use their IDs on the web.
        guard url.scheme == "dailyintentions", url.query == nil, url.fragment == nil else { return nil }
        switch url.host {
        case "new" where url.path.isEmpty || url.path == "/": self = .new
        case "intention":
            let parts = url.path.split(separator: "/")
            guard parts.count == 1, let id = UUID(uuidString: String(parts[0])) else { return nil }
            self = .existing(id)
        default: return nil
        }
    }
}
