import Foundation
import SwiftUI
import CoreText
import ImageIO
import CryptoKit
import UniformTypeIdentifiers

// One Codable representation for the app, its previews and the widget extension.
// Optional fields keep pre-editorial App Group payloads decodable.
struct ThemeData: Codable, Equatable {
    let backgroundColor: String
    let textColor: String
    let accentColor: String?
    let fontName: String?
    var styleID: String? = nil
    var backgroundImageURL: String? = nil
    var attributionText: String? = nil
    var attributionURL: String? = nil
    var cachedImageKey: String? = nil
    var remotePhotoSHA256: String? = nil

    static func mock() -> Self { WidgetTheme.forest }
}

struct WidgetRGB: Equatable {
    var red: Double
    var green: Double
    var blue: Double

    init(_ red: Double, _ green: Double, _ blue: Double) { self.red = red; self.green = green; self.blue = blue }
    init?(hex: String) {
        var raw = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.hasPrefix("#") { raw.removeFirst() }
        guard raw.count == 3 || raw.count == 6 || raw.count == 8,
              let value = UInt64(raw, radix: 16) else { return nil }
        if raw.count == 3 { self.init(Double((value >> 8) & 15)/15, Double((value >> 4) & 15)/15, Double(value & 15)/15) }
        else if raw.count == 8 {
            // Legacy ARGB; a widget's backing paper is deliberately opaque.
            self.init(Double((value >> 16) & 255)/255, Double((value >> 8) & 255)/255, Double(value & 255)/255)
        } else { self.init(Double((value >> 16) & 255)/255, Double((value >> 8) & 255)/255, Double(value & 255)/255) }
    }
    var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: 1) }
    var luminance: Double {
        func linear(_ x: Double) -> Double { x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055, 2.4) }
        return 0.2126*linear(red) + 0.7152*linear(green) + 0.0722*linear(blue)
    }
    func ratio(to other: Self) -> Double { (max(luminance,other.luminance)+0.05)/(min(luminance,other.luminance)+0.05) }
    func mixed(with other: Self, amount: Double) -> Self {
        Self(red+(other.red-red)*amount, green+(other.green-green)*amount, blue+(other.blue-blue)*amount)
    }
    static let white = Self(1,1,1), black = Self(0,0,0)
}

/// Approved offline image options. ID is persisted in the existing theme
/// preference; photos never require a URL, user photo access, or a request.
/// The exact bundled JPEGs are graded for pure black/white ink, then checked
/// pixel-by-pixel after compression (including every possible family crop).
struct WidgetBundledPhoto: Identifiable {
    let id: String
    let backgroundHex: String
    let darkInk: Bool
    let generated: Bool
    let horizontalAnchor: CGFloat
    let verticalAnchor: CGFloat
    var theme: ThemeData { ThemeData(backgroundColor:backgroundHex,textColor:darkInk ? "#000000":"#FFFFFF",accentColor:nil,fontName:nil,styleID:id) }
    static let all: [Self] = [
        .init(id:"photo-misty-forest",backgroundHex:"#14332B",darkInk:false,generated:true,horizontalAnchor:0.72,verticalAnchor:0.83),
        .init(id:"photo-quiet-coast",backgroundHex:"#CEDAE5",darkInk:true,generated:true,horizontalAnchor:0.5,verticalAnchor:1),
        .init(id:"photo-rainy-window",backgroundHex:"#392517",darkInk:false,generated:true,horizontalAnchor:0.80,verticalAnchor:0.82),
        .init(id:"photo-mountain-dawn",backgroundHex:"#30243D",darkInk:false,generated:true,horizontalAnchor:0.5,verticalAnchor:0.90),
        .init(id:"photo-ripples",backgroundHex:"#D7CCD2",darkInk:true,generated:false,horizontalAnchor:0.5,verticalAnchor:0.5),
        .init(id:"photo-golden-peaks",backgroundHex:"#302B23",darkInk:false,generated:false,horizontalAnchor:0.5,verticalAnchor:0.58),
        .init(id:"photo-stars",backgroundHex:"#101F29",darkInk:false,generated:false,horizontalAnchor:0.5,verticalAnchor:0.72),
        .init(id:"photo-sandstone",backgroundHex:"#E3C0AD",darkInk:true,generated:false,horizontalAnchor:0.5,verticalAnchor:0.5),
        .init(id:"photo-pine",backgroundHex:"#25372D",darkInk:false,generated:false,horizontalAnchor:0.50,verticalAnchor:0.62),
        .init(id:"photo-rock-spires",backgroundHex:"#303031",darkInk:false,generated:false,horizontalAnchor:0.5,verticalAnchor:0.55),
    ]
    static func find(_ id: String?) -> Self? { guard let id else { return nil }; return all.first { $0.id == id } }
    func image(resourceDirectory:URL? = nil, targetSize:CGSize? = nil, displayScale:CGFloat = 1) -> CGImage? {
        // Directory injection exists solely for the standalone host visual proof.
        // The shipping app and widget use the same local resource folder.
        guard let file = resourceDirectory?.appendingPathComponent(id+".jpg") ?? Bundle.main.url(forResource:id,withExtension:"jpg",subdirectory:"WidgetEditorialPhotos"),
              let size = try? file.resourceValues(forKeys:[.fileSizeKey]), (size.fileSize ?? Int.max) <= 350_000,
              let source = CGImageSourceCreateWithURL(file as CFURL,[kCGImageSourceShouldCache:false] as CFDictionary) else { return nil }
        var maxPixels = 1280
        if let targetSize, targetSize.width>0,targetSize.height>0,targetSize.width.isFinite,targetSize.height.isFinite,displayScale.isFinite,displayScale>0,
           let props=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],
           let sourceWidth=props[kCGImagePropertyPixelWidth] as? CGFloat, let sourceHeight=props[kCGImagePropertyPixelHeight] as? CGFloat,
           sourceWidth>0,sourceHeight>0 {
            let scale=min(4,displayScale)
            let needed=max(targetSize.width*scale/sourceWidth,targetSize.height*scale/sourceHeight)*max(sourceWidth,sourceHeight)
            maxPixels=min(1280,max(128,Int(ceil(needed))))
        }
        return CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:maxPixels,kCGImageSourceCreateThumbnailWithTransform:true] as CFDictionary)
    }
}

struct WidgetTheme {
    // The historic five IDs and their original colors remain exact. Artwork uses
    // a tailored tonal field above those colors; old saved triples still migrate.
    static let ocean = ThemeData(backgroundColor: "#1E3A8A", textColor: "#FFFFFF", accentColor: "#60A5FA", fontName: nil, styleID: "ocean")
    static let sunset = ThemeData(backgroundColor: "#FCD34D", textColor: "#78350F", accentColor: "#FB923C", fontName: nil, styleID: "sunset")
    static let forest = ThemeData(backgroundColor: "#166534", textColor: "#FFFFFF", accentColor: "#86EFAC", fontName: nil, styleID: "forest")
    static let minimal = ThemeData(backgroundColor: "#FFFFFF", textColor: "#000000", accentColor: "#808080", fontName: nil, styleID: "minimal")
    static let midnight = ThemeData(backgroundColor: "#0F172A", textColor: "#FFFFFF", accentColor: "#818CF8", fontName: nil, styleID: "midnight")
    static let linen = ThemeData(backgroundColor: "#F4E6CB", textColor: "#42372B", accentColor: "#93784C", fontName: nil, styleID: "linen")
    static let clay = ThemeData(backgroundColor: "#673A35", textColor: "#FFF2DD", accentColor: "#D99272", fontName: nil, styleID: "clay")
    static let dawn = ThemeData(backgroundColor: "#EAD8D9", textColor: "#41354C", accentColor: "#9587B2", fontName: nil, styleID: "dawn")
    static let presets = [ocean, sunset, forest, minimal, midnight, linen, clay, dawn]
    static func preset(for id: String?) -> ThemeData? { guard let id else { return nil }; return presets.first { $0.styleID == id } ?? WidgetBundledPhoto.find(id)?.theme ?? WidgetRemoteCatalog.cached()?.photos.first(where: { $0.id == id })?.theme }
    static func style(for theme: ThemeData) -> String {
        if let styleID = theme.styleID {
            if WidgetRemoteCatalog.isRemoteID(styleID) { return styleID }
            return preset(for: styleID)?.styleID ?? "custom"
        }
        // Pre-upgrade payloads did not encode preset identity. Match all three
        // colors exactly, never infer from one similar color or from language.
        guard theme.fontName == nil, theme.backgroundImageURL == nil else { return "custom" }
        return presets.first { $0.backgroundColor.caseInsensitiveCompare(theme.backgroundColor) == .orderedSame &&
            $0.textColor.caseInsensitiveCompare(theme.textColor) == .orderedSame && $0.accentColor?.uppercased() == theme.accentColor?.uppercased() }?.styleID ?? "custom"
    }
    static func color(from hex: String) -> Color { (WidgetRGB(hex: hex) ?? WidgetRGB(0.5,0.5,0.5)).color }
}

/// The reading field and artwork are designed together. Choose a safe foreground
/// against all possible art extremes, not just against the unpainted base color.
struct WidgetEditorialPalette {
    let field: WidgetRGB
    let ink: WidgetRGB
    let accent: WidgetRGB
    let style: String
    static let artOpacity = 0.14
    static let photoOpacity = 0.10
    init(theme: ThemeData) {
        let style = WidgetTheme.style(for: theme)
        self.style = style
        if WidgetRemoteCatalog.isRemoteID(style) {
            self.field = WidgetRGB(0.08,0.10,0.12); self.ink = .white; self.accent = .white
            return
        }
        if let photograph = WidgetBundledPhoto.find(style) {
            // Fixed ink is paired with the independently verified luminance
            // envelope of the exact bundled photograph. A corrupt preference
            // cannot place arbitrary low-contrast custom ink on this image.
            self.field = WidgetRGB(hex:photograph.backgroundHex) ?? .black
            self.ink = photograph.darkInk ? .black:.white
            self.accent = self.ink
            return
        }
        let custom = WidgetRGB(hex: theme.backgroundColor) ?? WidgetRGB.black
        let artField: [String:String] = ["ocean":"#18364D", "sunset":"#F6DCA4", "forest":"#143D32", "minimal":"#F5F4F0", "midnight":"#101B36", "linen":"#F4E6CB", "clay":"#673A35", "dawn":"#EAD8D9"]
        let original = artField[style].flatMap(WidgetRGB.init(hex:)) ?? custom
        let requested = WidgetRGB(hex: theme.textColor) ?? .white
        // Up to 14% illustration / 10% photo. The final field may move a little
        // toward paper/ink only for an otherwise impossible custom contrast.
        var chosenField = original
        let alpha = max(Self.artOpacity, Self.photoOpacity)
        func minimum(_ foreground: WidgetRGB, _ field: WidgetRGB) -> Double {
            min(foreground.ratio(to: field.mixed(with: .white, amount: alpha)), foreground.ratio(to: field.mixed(with: .black, amount: alpha)))
        }
        var chosenInk = requested
        if minimum(chosenInk, chosenField) < 4.5 {
            chosenInk = minimum(.black, chosenField) >= minimum(.white, chosenField) ? .black : .white
            if minimum(chosenInk, chosenField) < 4.5 {
                let other = chosenInk == .black ? WidgetRGB.white : .black
                for _ in 0..<20 where minimum(chosenInk, chosenField) < 4.5 { chosenField = chosenField.mixed(with: other, amount: 0.12) }
            }
        }
        self.field = chosenField; self.ink = chosenInk
        self.accent = WidgetRGB(hex: theme.accentColor ?? "") ?? chosenInk
    }
    var worstTextContrast: Double {
        min(ink.ratio(to: field.mixed(with: .white, amount: Self.artOpacity)), ink.ratio(to: field.mixed(with: .black, amount: Self.artOpacity)))
    }
    func font(for theme: ThemeData, size: CGFloat) -> Font {
        if let name = theme.fontName, !name.isEmpty {
            if name == "SF Pro Text" || name == "SF Pro Display" { return .system(size: size, weight: .medium) }
            if Self.installedFonts.contains(name) { return .custom(name, fixedSize: size) }
        }
        return .system(size: size, weight: .medium, design: style == "custom" ? .default : .serif)
    }
    private static let installedFonts: Set<String> = Set((CTFontManagerCopyAvailablePostScriptNames() as? [String]) ?? [])
}

enum WidgetDayPhase: Int, CaseIterable {
    case night, dawn, day, dusk
    init(date: Date, calendar: Calendar = .current) {
        switch calendar.component(.hour, from: date) {
        case 6..<10: self = .dawn
        case 10..<18: self = .day
        case 18..<22: self = .dusk
        default: self = .night
        }
    }
    /// A finite number of civil-clock changes; not a claim about local sunrise.
    static func futureChanges(after date: Date, before limit: Date, calendar: Calendar = .current) -> [Date] {
        let midnight = calendar.startOfDay(for: date)
        var last = date
        return [6,10,18,22].compactMap { hour in
            guard let next = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: midnight), next.timeIntervalSince(last) >= 300,
                  limit.timeIntervalSince(next) >= 300 else { return nil }
            last = next; return next
        }
    }
}

/// A read-only, bounded, app-group copy of an already cached, original HTTPS
/// image. The widget never performs network IO or follows a caller-supplied path.
/// No arbitrary files; filenames are SHA-256 URL identities and only tiny JPEGs.
enum WidgetCachedArtwork {
    static let group = "group.com.nathanfennel.Attunetion"
    static let byteLimit = 160_000
    private static let sourceLimit = 8_000_000
    static func identity(for url: URL) -> String? {
        guard url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return nil }
        return SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    private static func file(for key: String, container: URL?) -> URL? {
        guard key.count == 64, key.unicodeScalars.allSatisfy({ (48...57).contains($0.value) || (97...102).contains($0.value) }),
              let container else { return nil }
        return container.appendingPathComponent("WidgetEditorialArtworkV1", isDirectory: true).appendingPathComponent(key + ".jpg")
    }
    private static func container() -> URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) }
    static func image(for theme: ThemeData, container override: URL? = nil) -> CGImage? {
        guard let raw = theme.backgroundImageURL, let url = URL(string: raw), let key = theme.cachedImageKey,
              key == identity(for: url), let file = file(for: key, container: override ?? container()),
              let info = try? file.resourceValues(forKeys: [.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]), info.isRegularFile == true,
              info.isSymbolicLink != true, (info.fileSize ?? Int.max) <= byteLimit,
              let parent = try? file.deletingLastPathComponent().resourceValues(forKeys: [.isSymbolicLinkKey,.isDirectoryKey]), parent.isSymbolicLink != true, parent.isDirectory == true,
              let bytes = try? Data(contentsOf: file), bytes.count <= byteLimit,
              let source = CGImageSourceCreateWithData(bytes as CFData, nil), CGImageSourceGetType(source) == UTType.jpeg.identifier as CFString else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways:true, kCGImageSourceThumbnailMaxPixelSize:640, kCGImageSourceCreateThumbnailWithTransform:true] as CFDictionary)
    }
    /// Main app only; explicitly uses cachedResponse, never a URLSession task.
    static func saveExisting(_ theme: ThemeData, cache: URLCache = .shared, container override: URL? = nil) -> String? {
        guard let raw = theme.backgroundImageURL, let url = URL(string: raw), let key = identity(for: url), let file = file(for: key, container: override ?? container()) else { return nil }
        var existingTheme = theme; existingTheme.cachedImageKey = key
        if image(for: existingTheme, container: override) != nil { return key }
        guard let cached = cache.cachedResponse(for: URLRequest(url: url)), cached.response.url == url,
              let response = cached.response as? HTTPURLResponse, response.statusCode == 200,
              response.mimeType?.hasPrefix("image/") == true, cached.data.count <= sourceLimit,
              let original = CGImageSourceCreateWithData(cached.data as CFData, [kCGImageSourceShouldCache:false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(original, 0, [kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:640,kCGImageSourceCreateThumbnailWithTransform:true] as CFDictionary) else { return nil }
        let bytes = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(bytes, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality:0.68] as CFDictionary)
        guard CGImageDestinationFinalize(dest), bytes.length <= byteLimit else { return nil }
        do {
            let directory = file.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let info = try directory.resourceValues(forKeys: [.isDirectoryKey,.isSymbolicLinkKey])
            guard info.isDirectory == true, info.isSymbolicLink != true else { return nil }
            // Bound widget's own cache without deleting any existing personal file or rotating keys.
            let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            guard files.count < 64 else { return nil }
            try (bytes as Data).write(to: file, options: [.atomic])
            return key
        } catch { return nil }
    }
}

/// Eight authored, deterministic vector compositions. The path work stays at the
/// edges and the opacity is capped globally; there is no text in any background.
struct WidgetEditorialArtwork: View {
    let theme: ThemeData
    let phase: WidgetDayPhase
    var allowsCachedPhoto = true
    var usesSystemBackground = false
    var photoResourceDirectory: URL? = nil
    @Environment(\.displayScale) private var displayScale
    private var palette: WidgetEditorialPalette { .init(theme: theme) }
    var body: some View {
        ZStack {
            if usesSystemBackground {
                // Clear/tinted Home Screen keeps system ink; a full-color
                // photograph must never sit beneath the system's replacement ink.
                Color.clear
            } else {
                palette.field.color
                if let asset = WidgetBundledPhoto.find(theme.styleID) {
                    bundledPhoto(asset)
                } else if WidgetRemoteCatalog.isRemoteID(theme.styleID), let picture = WidgetRemoteCatalog.image(for:theme) {
                    GeometryReader { proxy in
                        Image(decorative: picture, scale: 1).resizable().scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                    }
                } else if allowsCachedPhoto, let picture = WidgetCachedArtwork.image(for: theme), theme.attributionText?.isEmpty != true, theme.attributionText != nil {
                    GeometryReader { proxy in
                        Image(decorative: picture, scale: 1).resizable().scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height).clipped()
                    }
                    .opacity(WidgetEditorialPalette.photoOpacity)
                } else {
                    Canvas { context, size in paint(context, size) }
                        .opacity(WidgetEditorialPalette.artOpacity)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func bundledPhoto(_ asset:WidgetBundledPhoto) -> some View {
        GeometryReader { proxy in
            if proxy.size.width>0,proxy.size.height>0,proxy.size.width.isFinite,proxy.size.height.isFinite,
               let image=asset.image(resourceDirectory:photoResourceDirectory,targetSize:proxy.size,displayScale:displayScale) {
                let sourceWidth=CGFloat(image.width), sourceHeight=CGFloat(image.height)
                let scale=max(proxy.size.width/sourceWidth,proxy.size.height/sourceHeight)
                let width=sourceWidth*scale, height=sourceHeight*scale
                // Physical crop anchors preserve the important detail when a
                // square composition is shown as wide medium or portrait large.
                // No lateral mirroring when content switches to RTL.
                Image(decorative:image,scale:1).resizable()
                    .frame(width:width,height:height)
                    .position(x:width/2+(proxy.size.width-width)*asset.horizontalAnchor,
                              y:height/2+(proxy.size.height-height)*asset.verticalAnchor)
            }
        }.clipped()
    }

    private func paint(_ original: GraphicsContext, _ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        var c = original
        c.scaleBy(x: size.width, y: size.height)
        let ink = palette.ink.color, accent = palette.accent.color
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
        func line(_ points: [CGPoint], color: Color, width: CGFloat = 0.003) {
            guard let first = points.first else { return }
            var path = Path(); path.move(to:first); for point in points.dropFirst() { path.addLine(to:point) }
            c.stroke(path, with:.color(color), style: StrokeStyle(lineWidth:width, lineCap:.round, lineJoin:.round))
        }
        func ellipse(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
            let actualW = w * min(1,size.height/size.width)
            let actualH = h * min(1,size.width/size.height)
            c.fill(Path(ellipseIn:CGRect(x:x+(w-actualW)/2,y:y+(h-actualH)/2,width:actualW,height:actualH)),with:.color(color))
        }
        func wave(_ y: CGFloat, _ amplitude: CGFloat, _ shade: Color, fill: Bool = false) {
            var path = Path(); path.move(to:p(-0.02,y))
            path.addCurve(to:p(0.52,y),control1:p(0.19,y-amplitude),control2:p(0.32,y+amplitude))
            path.addCurve(to:p(1.02,y-amplitude*0.4),control1:p(0.73,y-amplitude),control2:p(0.87,y+amplitude))
            if fill { path.addLine(to:p(1.02,1.05)); path.addLine(to:p(-0.02,1.05)); path.closeSubpath(); c.fill(path,with:.color(shade)) }
            else { c.stroke(path,with:.color(shade),style:StrokeStyle(lineWidth:0.004,lineCap:.round)) }
        }
        func mountain(_ y: CGFloat, _ lift: CGFloat, _ shade: Color) {
            var path=Path();path.move(to:p(-0.04,1.04));path.addLine(to:p(-0.04,y+0.07))
            path.addQuadCurve(to:p(0.25,y-lift),control:p(0.10,y-0.1));path.addQuadCurve(to:p(0.55,y+0.03),control:p(0.39,y-lift/2))
            path.addQuadCurve(to:p(0.80,y-lift*0.8),control:p(0.67,y-0.04));path.addQuadCurve(to:p(1.04,y+0.04),control:p(0.94,y-lift/3))
            path.addLine(to:p(1.04,1.04));path.closeSubpath();c.fill(path,with:.color(shade))
        }
        func branch(x: CGFloat, y: CGFloat, dx: CGFloat, dy: CGFloat, count: Int) {
            line([p(x,y),p(x+dx,y+dy)],color:ink.opacity(0.75),width:0.004)
            for i in 1...count {
                let t=CGFloat(i)/CGFloat(count+1), cx=x+dx*t, cy=y+dy*t
                for sign: CGFloat in [-1,1] {
                    var leaf=Path();leaf.move(to:p(cx,cy));let tip=p(cx+sign*(0.075-0.038*t),cy-0.055)
                    leaf.addQuadCurve(to:tip,control:p(cx+sign*0.072,cy+0.006))
                    leaf.addQuadCurve(to:p(cx,cy),control:p(cx+sign*0.006,cy-0.072));leaf.closeSubpath()
                    c.fill(leaf,with:.color(sign>0 ? accent:ink.opacity(0.7)))
                }
            }
        }
        // Phase shifts the elevation of one distant disc, not a fictional local sun position.
        let phaseY: [CGFloat] = [0.09,0.27,0.05,0.30]
        switch palette.style {
        case "forest":
            mountain(0.85,0.14,accent.opacity(0.7));mountain(0.93,0.08,ink.opacity(0.3))
            branch(x:0.96,y:1.04,dx:-0.15,dy:-0.53,count:7)
            branch(x:1.03,y:0.83,dx:-0.06,dy:-0.59,count:6)
            branch(x:0.04,y:1.03,dx:0.09,dy:-0.34,count:4)
        case "ocean":
            for i in 0..<5 { wave(0.66+CGFloat(i)*0.065,0.10-CGFloat(i)*0.011,i%2==0 ? accent:ink.opacity(0.75),fill:i==4) }
            ellipse(0.73,phaseY[phase.rawValue],0.19,0.19,accent.opacity(0.65))
        case "sunset":
            ellipse(0.71,phaseY[phase.rawValue]+0.12,0.22,0.22,accent)
            mountain(0.78,0.16,accent);mountain(0.88,0.12,ink.opacity(0.5));mountain(0.97,0.08,ink.opacity(0.8))
        case "midnight":
            ellipse(0.74,0.10+(phase == .dusk ? 0.12:0),0.18,0.18,accent)
            for i in 0..<36 { let x=CGFloat((i*37+19)%97)/97, y=CGFloat((i*23+7)%80)/100
                if x>0.67 || y<0.17 { ellipse(x,y,0.004+CGFloat(i%3)*0.003,0.004+CGFloat(i%3)*0.003,ink) }
            }
            mountain(0.90,0.10,accent.opacity(0.6))
        case "minimal", "linen":
            // Sparse deterministic paper fibers, printed border forms, and ink sprig.
            for i in 0..<170 { let x=CGFloat((i*37+7)%173)/173, y=CGFloat((i*59+19)%179)/179
                line([p(x,y),p(x+0.006+CGFloat(i%4)*0.003,y+0.001)],color:ink.opacity(i%4==0 ? 0.25:0.09),width:0.001)
            }
            if palette.style == "linen" { branch(x:0.92,y:1.03,dx:-0.08,dy:-0.41,count:5) }
            else { wave(0.91,0.045,accent.opacity(0.8));wave(0.94,0.045,ink.opacity(0.35)) }
        case "clay":
            for i in 0..<6 { wave(0.77+CGFloat(i)*0.041,0.16-CGFloat(i)*0.011,i%2==0 ? accent:ink.opacity(0.65),fill:i==5) }
            var arc=Path();arc.move(to:p(0.77,-0.05));arc.addQuadCurve(to:p(1.04,0.40),control:p(0.98,0.08));c.stroke(arc,with:.color(accent),style:StrokeStyle(lineWidth:0.035,lineCap:.round))
        case "dawn":
            ellipse(0.72,phaseY[phase.rawValue]+0.09,0.24,0.24,accent)
            mountain(0.76,0.11,accent);mountain(0.90,0.15,ink.opacity(0.52));mountain(0.98,0.07,accent.opacity(0.6))
        default:
            wave(0.92,0.06,accent.opacity(0.65));wave(0.97,0.04,ink.opacity(0.4))
        }
    }
}

enum EditorialWidgetSize { case small, medium, large }

/// The exact same type, art, and layout are rendered in WidgetKit and the app's
/// appearance previews. Parent supplies a content-area proposal (WidgetKit has
/// already inset its system margins); only the text measurement uses geometry.
struct WidgetEditorialCard: View {
    let text: String
    let scopeTitle: String
    let scopeIcon: String
    let dateLabel: String?
    let quote: String?
    let interval: DateInterval?
    let date: Date
    let theme: ThemeData
    let size: EditorialWidgetSize
    let usesSystemInk: Bool
    var isEmpty = false
    var previewStaticProgress = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title3) private var scaledBase = 20.0

    private var palette: WidgetEditorialPalette { .init(theme: theme) }
    private var ink: Color { usesSystemInk ? .primary : palette.ink.color }
    private var base: CGFloat {
        let value: CGFloat = size == .small ? 21 : size == .medium ? 25 : 34
        return value * min(1.7, max(0.9, scaledBase/20))
    }
    private var minimum: CGFloat { size == .small ? 13 : size == .medium ? 16 : 20 }
    private var hasImage: Bool { size != .small && !dynamicTypeSize.isAccessibilitySize && theme.cachedImageKey != nil && theme.attributionText?.isEmpty == false && WidgetCachedArtwork.image(for:theme) != nil }

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.height < 116 || dynamicTypeSize.isAccessibilitySize
            if size == .small {
                smallCard(width:proxy.size.width,height:proxy.size.height,compact:compact)
            } else {
                let showQuote = size == .large && !compact && proxy.size.height >= 228 && quote?.isEmpty == false
                let headerHeight: CGFloat = compact ? 15 : 19
                let footerHeight: CGFloat = compact ? 0 : (hasImage && size != .small ? 26 : 15)
                let quoteHeight: CGFloat = showQuote ? min(54, proxy.size.height*0.18) : 0
                let gap: CGFloat = compact ? 5 : 8
                let textHeight = max(1, proxy.size.height - headerHeight - footerHeight - quoteHeight - (showQuote ? gap*3 : gap*2))
                VStack(alignment: .leading, spacing: gap) {
                    header(compact: compact).frame(height:headerHeight)
                    readableText(width:proxy.size.width, height:textHeight)
                        .frame(width:proxy.size.width,height:textHeight,alignment:.leading)
                    if showQuote, let quote { Text(verbatim: quote).font(.system(size:14,weight:.regular,design:.serif)).italic()
                        .lineLimit(2).truncationMode(.tail).foregroundStyle(ink).frame(height:quoteHeight,alignment:.topLeading) }
                    if !compact { footer.frame(height:footerHeight,alignment:.bottomLeading) }
                }
                .frame(width:proxy.size.width,height:proxy.size.height,alignment:.topLeading)
            }
        }
        .accessibilityElement(children: .combine)
        .foregroundStyle(ink)
    }

    /// Small widgets have scarce vertical room. Try complete text with the
    /// normal editorial chrome first; then trade optional visible metadata for
    /// the intact intention, rather than shrinking below a readable floor.
    /// A single system margin has already been applied outside this view.
    private func smallCard(width: CGFloat, height: CGFloat, compact: Bool) -> some View {
        let floor = minimum + (dynamicTypeSize.isAccessibilitySize ? 2 : 0)
        let preferred = max(floor,base)
        let next = max(floor,preferred*0.85)
        return ViewThatFits(in:.vertical) {
            if !compact {
                smallFullCandidate(fontSize:preferred,width:width,showsFooter:true)
                smallFullCandidate(fontSize:next,width:width,showsFooter:true)
                smallFullCandidate(fontSize:floor,width:width,showsFooter:true)
            }
            smallFullCandidate(fontSize:preferred,width:width,showsFooter:false)
            smallFullCandidate(fontSize:next,width:width,showsFooter:false)
            smallFullCandidate(fontSize:floor,width:width,showsFooter:false)
            smallFocusCandidate(fontSize:next,width:width)
            smallFocusCandidate(fontSize:floor,width:width)
            // Even the text-first layout cannot fit this intention. Use the
            // established explicit ellipsis + app route, never paraphrase.
            VStack(alignment:.leading,spacing:5) {
                header(compact:true).frame(height:15)
                readableText(width:width,height:max(1,height-20))
            }
            .frame(width:width,height:height,alignment:.leading)
        }
        .frame(width:width,height:height,alignment:.leading)
    }

    private func smallFullCandidate(fontSize:CGFloat,width:CGFloat,showsFooter:Bool) -> some View {
        VStack(alignment:.leading,spacing:0) {
            header(compact:!showsFooter).frame(height:showsFooter ? 19:13)
            Spacer(minLength:showsFooter ? 6:5)
            exact(fontSize).privacySensitive()
            Spacer(minLength:showsFooter ? 6:0)
            if showsFooter { footer.frame(height:15) }
        }
        .frame(width:width,alignment:.leading)
    }

    private func smallFocusCandidate(fontSize:CGFloat,width:CGFloat) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Spacer(minLength:0)
            exact(fontSize).privacySensitive()
            if let interval, interval.duration>0 {
                progress(interval).frame(width:40,height:3)
                    .accessibilityLabel(Text("Intention period progress"))
            }
            Spacer(minLength:0)
        }
        .frame(width:width,alignment:.leading)
        .accessibilityElement(children:.combine)
        .accessibilityLabel(Text(verbatim:[scopeTitle,dateLabel,text].compactMap{$0}.joined(separator:", ")))
        .privacySensitive()
    }

    private func header(compact: Bool) -> some View {
        HStack(spacing:5) {
            Image(systemName:scopeIcon).font(.system(size:compact ? 11:12,weight:.medium)).accessibilityHidden(true)
            Text(verbatim:scopeTitle).font(.system(size:compact ? 10:11,weight:.semibold)).lineLimit(1)
                .accessibilityLabel(Text(verbatim:compact ? [scopeTitle,dateLabel].compactMap{$0}.joined(separator:", ") : scopeTitle))
            Spacer(minLength:4)
            if let interval, interval.duration > 0 {
                progress(interval).frame(width:size == .small ? 27:42).accessibilityLabel(Text("Intention period progress"))
            }
        }
    }
    @ViewBuilder private func progress(_ interval: DateInterval) -> some View {
        if reduceMotion || previewStaticProgress || date < interval.start || date >= interval.end {
            let fraction = min(1,max(0,date.timeIntervalSince(interval.start)/interval.duration))
            // Real static date fraction for Reduce Motion and actual-size app
            // previews; also works in a host ImageRenderer without NSProgress.
            GeometryReader { proxy in
                ZStack(alignment:.leading) {
                    Capsule().fill(ink.opacity(0.23))
                    Capsule().fill(ink).frame(width:proxy.size.width*fraction)
                }
            }
            .frame(height:3)
            .accessibilityElement(children:.ignore)
            .accessibilityValue(Text(fraction.formatted(.percent.precision(.fractionLength(0)))))
        } else {
            ProgressView(timerInterval:interval.start...interval.end,countsDown:false,label:{EmptyView()},currentValueLabel:{EmptyView()})
                .progressViewStyle(.linear).tint(ink)
        }
    }
    private var footer: some View {
        VStack(alignment:.leading,spacing:2) {
            HStack(spacing:4) {
                if let dateLabel { Text(verbatim:dateLabel).lineLimit(1).minimumScaleFactor(0.8) }
                Spacer(minLength:1)
                if isEmpty { Text("Tap to create").lineLimit(1).minimumScaleFactor(0.8) }
                Image(systemName: "arrow.up.forward").font(.system(size:10,weight:.medium)).accessibilityHidden(true)
            }
            if hasImage, size != .small, let credit=theme.attributionText { Text(verbatim:credit).lineLimit(1).minimumScaleFactor(0.8) }
        }
        .font(.system(size:11,weight:.medium))
    }
    private func exact(_ fontSize: CGFloat) -> some View {
        Text(verbatim: text).font(palette.font(for:theme,size:fontSize)).multilineTextAlignment(.leading)
            .lineSpacing(1).fixedSize(horizontal:false,vertical:true)
    }
    private func readableText(width: CGFloat, height: CGFloat) -> some View {
        let minSize = max(minimum, dynamicTypeSize.isAccessibilitySize ? minimum+2:minimum)
        let preferred=max(minSize,base)
        let sizes = [preferred, max(minSize,preferred*0.87), max(minSize,preferred*0.74), minSize]
        return ViewThatFits(in:.vertical) {
            exact(sizes[0]).frame(width:width,alignment:.leading)
            exact(sizes[1]).frame(width:width,alignment:.leading)
            exact(sizes[2]).frame(width:width,alignment:.leading)
            exact(sizes[3]).frame(width:width,alignment:.leading)
            // Only if none of the complete original-text candidates fits.
            // Keep a full accessible label and an explicit open affordance.
            VStack(alignment:.leading,spacing:3) {
                Text(verbatim:text).font(palette.font(for:theme,size:minSize)).multilineTextAlignment(.leading)
                    .lineLimit(max(1,Int((height-15)/(minSize*1.35)))).truncationMode(.tail)
                    .frame(width:width,alignment:.leading)
                if height>=minSize*1.35+15 { Text("Open Attunetion").font(.system(size:10,weight:.semibold)).lineLimit(1) }
            }
            .frame(width:width,height:height,alignment:.leading)
        }
        .frame(width:width,height:height,alignment:.leading)
        .accessibilityElement(children:.ignore).accessibilityLabel(Text(verbatim:text))
        .privacySensitive()
    }
}

// Public static catalog. Shared code is also compiled into the widget; the
// extension only reads the atomic App Group files, never makes a request.
struct WidgetRemotePhoto: Codable, Equatable, Identifiable {
    let id: String
    let name: String
    let category: String
    let localizedNames: [String:String]?
    let sha256: String
    let byteLength: Int
    let width: Int
    let height: Int
    var theme: ThemeData {
        ThemeData(backgroundColor:"#141A1F",textColor:"#FFFFFF",accentColor:nil,fontName:nil,styleID:id,remotePhotoSHA256:sha256)
    }
    var displayName: String {
        for language in Locale.preferredLanguages {
            if let exact = localizedNames?[language] { return exact }
            if let base = language.split(separator:"-").first, let translated = localizedNames?[String(base)] { return translated }
        }
        return name
    }
}

struct WidgetRemoteCatalog: Codable, Equatable {
    let schemaVersion: Int
    let revision: Int
    let photos: [WidgetRemotePhoto]
    var localizedCategories:[String:[String:String]]? = nil
    static let base = URL(string:"https://attunetion.nathanfennel.com/widget-backgrounds/v1/")!
    static let catalogV2URL = URL(string:"https://attunetion.nathanfennel.com/widget-backgrounds/v2/catalog.json")!
    static let manifestLimit = 512 * 1024
    static let legacyManifestLimit = 96_000
    static let imageLimit = 200_000
    static let maxPhotos = 720
    static let legacyMaxPhotos = 80
    static let v2CacheName="catalog-v2.json"
    static let v2BackupName="catalog-v2-backup.json"
    static let v2SeenName="catalog-v2-seen"
    static func cacheName(schema:Int)->String {schema==2 ? v2CacheName:"catalog.json"}
    var categories:[String] {Array(Set(photos.map(\.category))).sorted{ $0.localizedStandardCompare($1) == .orderedAscending }}
    func displayCategory(_ category:String)->String {
        let values=localizedCategories?[category] ?? [:]
        for language in Locale.preferredLanguages {
            if let exact=values[language] {return exact}
            if let base=language.split(separator:"-").first,let value=values[String(base)] {return value}
        }
        return category
    }
    func filteredPhotos(query:String,category:String?)->[WidgetRemotePhoto] {
        let term=query.trimmingCharacters(in:.whitespacesAndNewlines)
        return photos.filter { p in
            (category==nil || p.category==category) && (term.isEmpty || p.displayName.localizedStandardContains(term) || p.name.localizedStandardContains(term) || p.category.localizedStandardContains(term) || displayCategory(p.category).localizedStandardContains(term))
        }
    }
    func accepts(_ next:Self)->Bool {
        guard next.schemaVersion>=schemaVersion,Set(next.photos.map(\.id)).count==next.photos.count else {return false}
        if next.schemaVersion==schemaVersion {
            guard next.revision>=revision,next.revision != revision || next==self else {return false}
        }
        let map=Dictionary(uniqueKeysWithValues:next.photos.map{($0.id,$0.sha256)})
        return photos.allSatisfy{map[$0.id]==$0.sha256}
    }
    static func isRemoteID(_ id:String?) -> Bool {
        guard let id, id.hasPrefix("remote-photo-"), id.count > 13, id.count <= 64 else { return false }
        return id.utf8.allSatisfy { (97...122).contains($0) || (48...57).contains($0) || $0 == 45 }
    }
    static func isSHA(_ sha:String) -> Bool {
        sha.utf8.count == 64 && sha.utf8.allSatisfy { (97...102).contains($0) || (48...57).contains($0) }
    }
    static func hash(_ bytes:Data) -> String {
        SHA256.hash(data:bytes).map { String(format:"%02x",$0) }.joined()
    }
    static func decode(_ data:Data) -> Self? {
        guard data.count <= manifestLimit, let catalog=try? JSONDecoder().decode(Self.self,from:data),
              [1,2].contains(catalog.schemaVersion),catalog.revision>0,
              (1...(catalog.schemaVersion==1 ? legacyMaxPhotos:maxPhotos)).contains(catalog.photos.count),
              data.count <= (catalog.schemaVersion==1 ? legacyManifestLimit:manifestLimit),
              Set(catalog.photos.map(\.id)).count == catalog.photos.count,
              Set(catalog.photos.map(\.sha256)).count == catalog.photos.count else { return nil }
        func clean(_ text:String,limit:Int) -> Bool {
            !text.isEmpty && text.count <= limit && text.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) }
        }
        let categories=Set(catalog.photos.map(\.category))
        guard catalog.schemaVersion==2 || catalog.localizedCategories==nil else {return nil}
        guard (catalog.localizedCategories ?? [:]).allSatisfy({ key,values in
            categories.contains(key) && values.count<=24 && values.allSatisfy{clean($0.key,limit:24) && clean($0.value,limit:80)}
        }) else {return nil}
        guard catalog.photos.allSatisfy({ photo in
            isRemoteID(photo.id) && isSHA(photo.sha256) && (1...imageLimit).contains(photo.byteLength) &&
            (512...1280).contains(photo.width) && (512...1280).contains(photo.height) &&
            clean(photo.name,limit:80) && clean(photo.category,limit:40) &&
            (photo.localizedNames?.count ?? 0) <= 24 && (photo.localizedNames ?? [:]).allSatisfy { clean($0.key,limit:24) && clean($0.value,limit:80) }
        }) else { return nil }
        return catalog
    }
    static func directory(_ override:URL? = nil) -> URL? {
        (override ?? FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:WidgetCachedArtwork.group))?
            .appendingPathComponent("WidgetRemoteCatalogV1",isDirectory:true)
    }
    static func safeFile(_ name:String,container:URL? = nil) -> URL? {
        guard let dir=directory(container), let parent=try? dir.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey]),
              parent.isDirectory == true,parent.isSymbolicLink != true else { return nil }
        let file=dir.appendingPathComponent(name)
        guard let info=try? file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey]),info.isRegularFile == true,info.isSymbolicLink != true else { return nil }
        return file
    }
    static func read(_ name:String,limit:Int,container:URL?=nil) -> Data? {
        guard let file=safeFile(name,container:container),let size=try? file.resourceValues(forKeys:[.fileSizeKey]).fileSize,size<=limit,
              let data=try? Data(contentsOf:file), data.count<=limit else { return nil }
        return data
    }
    static func hasV2Cache(container:URL?=nil)->Bool {
        guard let dir=directory(container),let info=try? dir.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey]),info.isDirectory==true,info.isSymbolicLink != true,
              let names=try? FileManager.default.contentsOfDirectory(atPath:dir.path) else {return false}
        return !Set([v2CacheName,v2BackupName,v2SeenName]).isDisjoint(with:names)
    }
    /// Durable accepted v2 identity survives loss of both metadata copies.
    /// A valid HTTPS successor cannot rebind or omit any accepted image ID,
    /// roll back a revision, or change the same revision's exact bytes.
    struct Recovery:Codable,Equatable {
        let schemaVersion,revision:Int
        let manifestSHA256:String
        let bindings:[String:String]
        init(catalog:WidgetRemoteCatalog,bytes:Data) {
            schemaVersion=2;revision=catalog.revision;manifestSHA256=WidgetRemoteCatalog.hash(bytes)
            bindings=Dictionary(uniqueKeysWithValues:catalog.photos.map{($0.id,$0.sha256)})
        }
        func accepts(_ value:WidgetRemoteCatalog,bytes:Data)->Bool {
            guard value.schemaVersion==2,value.revision>=revision,
                  value.revision != revision || WidgetRemoteCatalog.hash(bytes)==manifestSHA256 else {return false}
            let map=Dictionary(uniqueKeysWithValues:value.photos.map{($0.id,$0.sha256)})
            return bindings.allSatisfy{map[$0.key]==$0.value}
        }
    }
    static func decodeRecovery(_ bytes:Data)->Recovery? {
        guard bytes.count<=manifestLimit,let value=try? JSONDecoder().decode(Recovery.self,from:bytes),value.schemaVersion==2,value.revision>0,
              isSHA(value.manifestSHA256),(1...maxPhotos).contains(value.bindings.count),Set(value.bindings.values).count==value.bindings.count,
              value.bindings.allSatisfy({isRemoteID($0.key) && isSHA($0.value)}) else {return nil}
        return value
    }
    private static func recovery(container:URL?)->Recovery? {
        guard let data=read(v2SeenName,limit:manifestLimit,container:container) else {return nil};return decodeRecovery(data)
    }
    private static func legacyCached(container:URL?)->Self? {
        if let bytes=read("catalog.json",limit:legacyManifestLimit,container:container),let value=decode(bytes),value.schemaVersion==1 {return value};return nil
    }
    static func acceptsPersisted(_ next:Self,bytes:Data,container:URL?=nil)->Bool {
        guard legacyCached(container:container)?.accepts(next) != false else {return false}
        if hasV2Cache(container:container) {
            guard let prior=recovery(container:container),prior.accepts(next,bytes:bytes) else {return false}
        }
        return true
    }
    private static func validV2(_ name:String,container:URL?)->Self? {
        guard let prior=recovery(container:container),let data=read(name,limit:manifestLimit,container:container),let value=decode(data),
              value.schemaVersion==2,value.revision==prior.revision,prior.accepts(value,bytes:data) else {return nil}
        return value
    }
    static func cached(container:URL? = nil) -> Self? {
        let legacy=legacyCached(container:container)
        if hasV2Cache(container:container) {
            let primary=validV2(v2CacheName,container:container),backup=validV2(v2BackupName,container:container)
            // Both valid copies must match the same accepted exact revision.
            if let primary,let backup,primary != backup {return nil}
            guard let result=primary ?? backup,legacy?.accepts(result) != false else {return nil};return result
        }
        return legacy
    }
    static func freshCache(_ catalog:Self,now:Date,container:URL?=nil)->Bool {
        let name=cacheName(schema:catalog.schemaVersion)
        guard let file=safeFile(name,container:container),let modified=try? file.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate,
              now.timeIntervalSince(modified)>=0,now.timeIntervalSince(modified)<86400,
              let bytes=read(name,limit:manifestLimit,container:container),let decoded=decode(bytes),decoded==catalog else {return false}
        // If a valid backup rescued a corrupt primary, try the network now.
        if catalog.schemaVersion==2 {return validV2(name,container:container)==catalog && validV2(v2BackupName,container:container)==catalog}
        return !hasV2Cache(container:container)
    }
    static func storeCatalog(_ data:Data,catalog:Self,container:URL?=nil)throws {
        guard decode(data)==catalog,acceptsPersisted(catalog,bytes:data,container:container) else {throw CocoaError(.fileWriteUnknown)}
        if catalog.schemaVersion==2 {
            // Record the exact accepted revision/map first, then both copies
            // atomically. A crash may require recovery, never a downgrade.
            let marker=try JSONEncoder().encode(Recovery(catalog:catalog,bytes:data))
            try write(marker,name:v2SeenName,container:container)
            try write(data,name:v2BackupName,container:container)
            try write(data,name:v2CacheName,container:container)
        } else {guard !hasV2Cache(container:container) else {throw CocoaError(.fileWriteUnknown)};try write(data,name:"catalog.json",container:container)}
    }
    static func verify(_ data:Data,photo:WidgetRemotePhoto) -> Bool {
        guard data.count == photo.byteLength, hash(data) == photo.sha256,
              let source=CGImageSourceCreateWithData(data as CFData,[kCGImageSourceShouldCache:false] as CFDictionary),
              CGImageSourceGetType(source)==UTType.jpeg.identifier as CFString,
              CGImageSourceGetCount(source)==1,
              let props=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],
              props[kCGImagePropertyPixelWidth] as? Int == photo.width,
              props[kCGImagePropertyPixelHeight] as? Int == photo.height,
              (props[kCGImagePropertyOrientation] as? Int ?? 1)==1 else { return false }
        return true
    }
    // Explicit sRGB raster darkening, rather than relying on a color-space-
    // dependent SwiftUI blend. Every channel is <=112/255, giving white ink
    // at least 4.95:1 against every pixel even after interpolation/cropping.
    static func scrubbed(_ bytes:Data) -> CGImage? {
        guard let source=CGImageSourceCreateWithData(bytes as CFData,nil),
              CGImageSourceGetType(source)==UTType.jpeg.identifier as CFString,CGImageSourceGetCount(source)==1,
              let props=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],
              let w=props[kCGImagePropertyPixelWidth] as? Int,let h=props[kCGImagePropertyPixelHeight] as? Int,
              (512...1280).contains(w),(512...1280).contains(h),
              let image=CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:768,kCGImageSourceCreateThumbnailWithTransform:true] as CFDictionary),
              let space=CGColorSpace(name:CGColorSpace.sRGB),
              let ctx=CGContext(data:nil,width:image.width,height:image.height,bitsPerComponent:8,bytesPerRow:image.width*4,space:space,
                                bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
              let raw=ctx.data else { return nil }
        ctx.draw(image,in:CGRect(x:0,y:0,width:image.width,height:image.height))
        let px=raw.bindMemory(to:UInt8.self,capacity:image.width*image.height*4)
        for i in stride(from:0,to:image.width*image.height*4,by:4) {
            for j in 0..<3 { px[i+j]=UInt8(Int(px[i+j])*112/255) }
        }
        return ctx.makeImage()
    }
    static func image(for theme:ThemeData,container:URL?=nil) -> CGImage? {
        guard isRemoteID(theme.styleID),let sha=theme.remotePhotoSHA256,isSHA(sha),
              let bytes=read(sha+".jpg",limit:imageLimit,container:container),hash(bytes)==sha else { return nil }
        return scrubbed(bytes)
    }
    static func cacheContains(_ photo:WidgetRemotePhoto,container:URL?=nil) -> Bool {
        guard let data=read(photo.sha256+".jpg",limit:imageLimit,container:container) else { return false }
        return verify(data,photo:photo)
    }
    static func write(_ data:Data,name:String,container:URL?=nil) throws {
        let catalogs:Set<String>=["catalog.json",v2CacheName,v2BackupName,v2SeenName]
        guard let dir=directory(container),catalogs.contains(name) || (name.hasSuffix(".jpg") && isSHA(String(name.dropLast(4)))) else {throw CocoaError(.fileWriteInvalidFileName)}
        guard data.count <= (catalogs.contains(name) ? (name=="catalog.json" ? legacyManifestLimit:manifestLimit):imageLimit),
              name != v2SeenName || decodeRecovery(data) != nil else {throw CocoaError(.fileWriteOutOfSpace)}
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let info=try dir.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
        guard info.isDirectory==true,info.isSymbolicLink != true else { throw CocoaError(.fileWriteUnknown) }
        let file=dir.appendingPathComponent(name)
        if let info=try? file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey]), info.isSymbolicLink==true { throw CocoaError(.fileWriteUnknown) }
        if !catalogs.contains(name) && !FileManager.default.fileExists(atPath:file.path) {
            let count=try FileManager.default.contentsOfDirectory(atPath:dir.path).filter{ $0.hasSuffix(".jpg") }.count
            guard count<maxPhotos else { throw CocoaError(.fileWriteOutOfSpace) }
        }
        try data.write(to:file,options:.atomic)
    }
}
