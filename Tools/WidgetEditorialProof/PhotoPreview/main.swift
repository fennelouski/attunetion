import SwiftUI
import AppKit
import Foundation
let photoDir=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
let destination=CommandLine.arguments[2]
let date=Date(timeIntervalSince1970:1798539720)
let interval=Calendar.current.dateInterval(of:.day,for:date)!
let shortText="Be present with family and focus on meaningful connections"
let longText="Today I will slow down, notice the people around me, listen without interruption, and make space for the small ordinary moments that remind me what matters most."
let rtlText="اليوم سأمنح نفسي مساحة للتأمل والاستماع بعناية إلى من أحب، وأتذكر أن اللحظات الصغيرة لها قيمة كبيرة."
struct PhotoCard:View {
 let asset:WidgetBundledPhoto;let size:EditorialWidgetSize;let w:CGFloat;let h:CGFloat;let text:String
 var systemInk=false;var rtl=false;var dynamic:DynamicTypeSize = .large
 var body:some View {
    WidgetEditorialCard(text:text,scopeTitle:rtl ? "اليوم":"Today",scopeIcon:"sun.max",dateLabel:rtl ? "٢٩ ديسمبر":"Dec 29",quote:size == .large ? "Choose a focus, then make space for it.":nil,interval:interval,date:date,theme:asset.theme,size:size,usesSystemInk:systemInk,previewStaticProgress:true)
      .padding(16).frame(width:w,height:h)
      .background { if systemInk { Color(nsColor:.windowBackgroundColor) };WidgetEditorialArtwork(theme:asset.theme,phase:.day,allowsCachedPhoto:false,usesSystemBackground:systemInk,photoResourceDirectory:photoDir) }
      .clipShape(RoundedRectangle(cornerRadius:23)).environment(\.dynamicTypeSize,dynamic).environment(\.layoutDirection,rtl ? .rightToLeft:.leftToRight).environment(\.locale,Locale(identifier:rtl ? "ar":"en-US")).environment(\.displayScale,3)
 }
}
@MainActor func render<V:View>(_ source:V,_ name:String) throws { let r=ImageRenderer(content:source);r.scale=2;let image=r.cgImage!;let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!;try data.write(to:URL(fileURLWithPath:destination+"/"+name));print("Rendered \(name) \(image.width)x\(image.height)") }
@MainActor func run() throws {
    try FileManager.default.createDirectory(atPath:destination,withIntermediateDirectories:true)
    let all=WidgetBundledPhoto.all
    precondition(all.count==10 && Set(all.map(\.id)).count==10 && WidgetTheme.presets.count==8)
    for a in all {
        precondition(WidgetTheme.preset(for:a.id)==a.theme && WidgetTheme.style(for:a.theme)==a.id)
        precondition(a.image(resourceDirectory:photoDir,targetSize:CGSize(width:158,height:158),displayScale:3) != nil)
        let ink=WidgetEditorialPalette(theme:a.theme).ink;precondition(ink == (a.darkInk ? .black:.white))
        let altered=ThemeData(backgroundColor:"#FFFFFF",textColor:a.darkInk ? "#FFFFFF":"#000000",accentColor:nil,fontName:nil,styleID:a.id)
        precondition(WidgetEditorialPalette(theme:altered).ink==ink,"low-contrast custom photo ink rejected")
    }
    let board=VStack(alignment:.leading,spacing:15) {
        Text("ATTUNETION   /   Photographic collection").font(.system(size:24,weight:.semibold,design:.serif))
        Text("Offline shared production views • 158 × 158 pt • original generated + Nathan Fennel photography").font(.caption).foregroundStyle(.secondary)
        ForEach(0..<2) { row in
            HStack(alignment:.top,spacing:16) {
                ForEach(Array(all[row*5..<(row+1)*5])) { p in
                    VStack(alignment:.leading,spacing:4) {
                        PhotoCard(asset:p,size:.small,w:158,h:158,text:shortText)
                        Text(p.id.replacingOccurrences(of:"photo-",with:"").replacingOccurrences(of:"-",with:" ").capitalized).font(.caption.weight(.medium))
                        Text(p.generated ? "Generated original":"Nathan Fennel").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }.padding(24).background(Color(nsColor:.windowBackgroundColor)).environment(\.colorScheme,.light)
    try render(board,"photographs.png")
    let families=VStack(alignment:.leading,spacing:16) {
        Text("ATTUNETION   /   Photographic sizes and contrast").font(.system(size:24,weight:.semibold,design:.serif))
        HStack(alignment:.top,spacing:16) {
            VStack(alignment:.leading,spacing:6) { PhotoCard(asset:all[1],size:.medium,w:338,h:158,text:shortText);Text("Medium • Quiet coast").font(.caption) }
            VStack(alignment:.leading,spacing:6) { PhotoCard(asset:all[2],size:.medium,w:338,h:158,text:shortText);Text("Medium • Rainy window").font(.caption) }
        }
        HStack(alignment:.top,spacing:16) {
            VStack(alignment:.leading,spacing:6) { PhotoCard(asset:all[0],size:.large,w:338,h:354,text:longText);Text("Large • Misty forest").font(.caption) }
            VStack(alignment:.leading,spacing:8) {
                HStack(spacing:16) { PhotoCard(asset:all[7],size:.small,w:158,h:158,text:rtlText,rtl:true);PhotoCard(asset:all[3],size:.small,w:158,h:158,text:shortText,dynamic:.accessibility3) }
                Text("Small • RTL and accessibility").font(.caption)
                PhotoCard(asset:all[4],size:.medium,w:338,h:158,text:shortText,systemInk:true)
                Text("System ink • photograph intentionally removed").font(.caption)
            }
        }
    }.padding(24).background(Color(nsColor:.windowBackgroundColor)).environment(\.colorScheme,.light)
    try render(families,"photographic-layouts.png")
    print("PASS ten photo identifiers, ten bundled source reads, fixed safe ink and prior eight vector options")
}
try MainActor.assumeIsolated { try run() }
