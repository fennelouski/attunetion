import SwiftUI
import AppKit
import Foundation

// Standalone host renderer of the actual shared production views. No extension
// launch, simulator, user intention, or device/preview widget registration.
@MainActor func require(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() { fatalError(message) }
}
let day = Calendar.current.date(from: DateComponents(year: 2026,month:12,day:29,hour:11,minute:22))!
let dateInterval = Calendar.current.dateInterval(of:.day,for:day)!
let shortText="Be present with family and focus on meaningful connections"
let longText="Today I will slow down, notice the people around me, listen without interruption, and make space for the small ordinary moments that remind me what matters most. I will return to this intention whenever the day becomes unexpectedly busy."
let rtlText="اليوم سأمنح نفسي مساحة للتأمل والاستماع بعناية إلى من أحب، وأتذكر أن اللحظات الصغيرة لها قيمة كبيرة."

struct SampleCard: View {
    let theme: ThemeData
    let size: EditorialWidgetSize
    let width: CGFloat
    let height: CGFloat
    let text: String
    let rtl: Bool
    var dynamic: DynamicTypeSize = .large
    var systemInk: Bool = false
    var empty: Bool = false
    var phase: WidgetDayPhase = .day
    var body: some View {
        WidgetEditorialCard(text:text,scopeTitle:rtl ? "اليوم":"Today",scopeIcon:"sun.max",dateLabel:empty ? nil:(rtl ? "٢٩ ديسمبر":"Dec 29"),quote:size == .large ? "Choose a focus, then make space for it.":nil,
                            interval:empty ? nil:dateInterval,date:day,theme:theme,size:size,usesSystemInk:systemInk,isEmpty:empty,previewStaticProgress:true)
        .padding(16) // simulates the system's usual content margin only in this host preview
        .frame(width:width,height:height)
        .background { if systemInk { Color(nsColor:.windowBackgroundColor) } else { WidgetEditorialArtwork(theme:theme,phase:phase,allowsCachedPhoto:false) } }
        .clipShape(RoundedRectangle(cornerRadius: size == .small ? 23:25,style:.continuous))
        .environment(\.dynamicTypeSize,dynamic)
        .environment(\.layoutDirection,rtl ? .rightToLeft:.leftToRight)
        .environment(\.locale,Locale(identifier:rtl ? "ar":"en-US"))
    }
}
@MainActor func render<V:View>(_ view: V, file: String) throws {
    let renderer = ImageRenderer(content:view);renderer.scale=2
    guard let image = renderer.cgImage, let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else { fatalError("No renderer result") }
    try data.write(to: URL(fileURLWithPath:file))
    print("rendered \(file) \(image.width)x\(image.height)")
}
@MainActor func run() throws {
    let destination=CommandLine.arguments[1]
    try FileManager.default.createDirectory(atPath:destination,withIntermediateDirectories:true)
    for theme in WidgetTheme.presets {
        let palette=WidgetEditorialPalette(theme:theme); require(palette.worstTextContrast>=4.5,"contrast for \(theme.styleID!)")
        print("contrast \(theme.styleID!) \(palette.worstTextContrast)")
    }
    for r in stride(from:0,through:255,by:17) { for g in stride(from:0,through:255,by:17) { for b in stride(from:0,through:255,by:17) {
        let hex=String(format:"#%02x%02x%02x",r,g,b)
        for ink in [hex,"#808080","#FFFFFF","#000000"] {
            require(WidgetEditorialPalette(theme:.init(backgroundColor:hex,textColor:ink,accentColor:nil,fontName:nil,styleID:"custom")).worstTextContrast>=4.5,"custom contrast \(hex) \(ink)")
        }
    } } }
    require(WidgetTheme.presets.count==8,"eight options")
    for theme in WidgetTheme.presets.prefix(5) {
        let legacy=ThemeData(backgroundColor:theme.backgroundColor,textColor:theme.textColor,accentColor:theme.accentColor,fontName:nil)
        let decoded=try JSONDecoder().decode(ThemeData.self,from:JSONEncoder().encode(legacy))
        require(WidgetTheme.style(for:decoded)==theme.styleID,"legacy migration")
    }
    let old = Data(##"{"backgroundColor":"#166534","textColor":"#FFFFFF","accentColor":"#86EFAC"}"##.utf8)
    let decoded=try JSONDecoder().decode(ThemeData.self,from:old); require(WidgetTheme.style(for:decoded)=="forest","legacy JSON")
    require(WidgetTheme.style(for:ThemeData(backgroundColor:decoded.backgroundColor,textColor:decoded.textColor,accentColor:decoded.accentColor,fontName:nil,styleID:"custom"))=="custom","explicit intention theme")
    require(WidgetCachedArtwork.identity(for:URL(string:"file:///etc/passwd")!) == nil,"reject arbitrary paths")
    require(WidgetCachedArtwork.identity(for:URL(string:"https://user:pass@example.com/p.jpg")!) == nil,"reject credentials")
    require(WidgetCachedArtwork.identity(for:URL(string:"https://example.com/p.jpg")!)?.count == 64,"safe cache identity")
    var calendar=Calendar(identifier:.gregorian);calendar.timeZone=TimeZone(identifier:"Europe/Amsterdam")!
    let spring=calendar.date(from:DateComponents(year:2026,month:3,day:29,hour:0))!
    let fall=calendar.date(from:DateComponents(year:2026,month:10,day:25,hour:0))!
    require(IntentionScope.day.interval(containing:spring,calendar:calendar)?.duration==23*3600,"23h DST day")
    require(IntentionScope.day.interval(containing:fall,calendar:calendar)?.duration==25*3600,"25h DST day")
    let nearDawn=calendar.date(byAdding:.minute,value:357,to:spring)!
    let limit=calendar.dateInterval(of:.day,for:spring)!.end
    let changes=WidgetDayPhase.futureChanges(after:nearDawn,before:limit,calendar:calendar)
    require(changes.allSatisfy{ $0.timeIntervalSince(nearDawn)>=300 && limit.timeIntervalSince($0)>=300 },"5m spacing")
    for pair in zip(changes,changes.dropFirst()) { require(pair.1.timeIntervalSince(pair.0)>=300,"adjacent spacing") }
    require(WidgetDayPhase(date:calendar.date(bySettingHour:6,minute:1,second:0,of:spring)!,calendar:calendar) == .dawn,"civil dawn")
    // Distinct eight real-sized cards; no generated/paraphrased user text.
    let board=VStack(alignment:.leading,spacing:16) {
        Text("ATTUNETION   /   Editorial widget collection").font(.system(size:24,weight:.semibold,design:.serif))
        Text("Host-rendered shared SwiftUI source • 158 × 158 pt • synthetic text").font(.caption).foregroundStyle(.secondary)
        ForEach(0..<2) { row in
            HStack(alignment:.top,spacing:16) {
                ForEach(Array(WidgetTheme.presets[(row*4)..<(row*4+4)]),id:\.styleID) { theme in
                    VStack(alignment:.leading,spacing:6) {
                        SampleCard(theme:theme,size:.small,width:158,height:158,text:shortText,rtl:false)
                        Text(theme.styleID!.capitalized).font(.caption.weight(.medium))
                    }
                }
            }
        }
    }.padding(24).background(Color(nsColor:.windowBackgroundColor)).environment(\.colorScheme,.light)
    try render(board,file:destination+"/collection.png")
    let layouts=VStack(alignment:.leading,spacing:18) {
        Text("ATTUNETION   /   Actual-size layout proof").font(.system(size:24,weight:.semibold,design:.serif))
        HStack(alignment:.top,spacing:16) {
            VStack(alignment:.leading,spacing:6) {
                SampleCard(theme:WidgetTheme.forest,size:.small,width:158,height:158,text:longText,rtl:false)
                Text("Small / long text").font(.caption)
            }
            VStack(alignment:.leading,spacing:6) {
                SampleCard(theme:WidgetTheme.ocean,size:.medium,width:338,height:158,text:shortText,rtl:false)
                Text("Medium / full text").font(.caption)
            }
            VStack(alignment:.leading,spacing:6) {
                SampleCard(theme:WidgetTheme.dawn,size:.small,width:158,height:158,text:rtlText,rtl:true)
                Text("Small / RTL").font(.caption)
            }
        }
        HStack(alignment:.top,spacing:16) {
            VStack(alignment:.leading,spacing:6) {
                SampleCard(theme:WidgetTheme.linen,size:.large,width:338,height:354,text:longText,rtl:false)
                Text("Large / original text + quote").font(.caption)
            }
            VStack(alignment:.leading,spacing:10) {
                HStack(alignment:.top,spacing:16) {
                    SampleCard(theme:WidgetTheme.clay,size:.small,width:158,height:158,text:shortText,rtl:false,dynamic:.accessibility3)
                    SampleCard(theme:WidgetTheme.minimal,size:.small,width:158,height:158,text:shortText,rtl:false,systemInk:true)
                }
                Text("Small / accessibility + system ink").font(.caption)
                SampleCard(theme:WidgetTheme.midnight,size:.medium,width:338,height:158,text:"Set your first intention",rtl:false,empty:true)
                Text("Medium / empty").font(.caption)
            }
        }
    }.padding(24).background(Color(nsColor:.windowBackgroundColor)).environment(\.colorScheme,.light)
    try render(layouts,file:destination+"/layouts.png")
    print("PASS: 8 themes, 16384 custom contrast pairs, legacy payload, URL constraints, DST and timeline spacing + 2 static boards")
}
try MainActor.assumeIsolated { try run() }
