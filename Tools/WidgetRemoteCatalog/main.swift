import Foundation
import SwiftUI
import CoreGraphics

@main struct Proof {
    static func main() throws {
        let input=URL(fileURLWithPath:CommandLine.arguments[1]), container=URL(fileURLWithPath:CommandLine.arguments[2])
        let data=try Data(contentsOf:input.appendingPathComponent("catalog.json"))
        guard let catalog=WidgetRemoteCatalog.decode(data),catalog.photos.count==40 else { fatalError("catalog") }
        precondition(WidgetTheme.presets.count==8 && WidgetBundledPhoto.all.count==10)
        try WidgetRemoteCatalog.write(data,name:"catalog.json",container:container)
        precondition(WidgetRemoteCatalog.cached(container:container)==catalog)
        for photo in catalog.photos {
            let bytes=try Data(contentsOf:input.appendingPathComponent(photo.sha256+".jpg"))
            precondition(WidgetRemoteCatalog.verify(bytes,photo:photo))
            precondition(!WidgetRemoteCatalog.verify(bytes+Data([0]),photo:photo))
            try WidgetRemoteCatalog.write(bytes,name:photo.sha256+".jpg",container:container)
            precondition(WidgetRemoteCatalog.cacheContains(photo,container:container))
            guard let image=WidgetRemoteCatalog.image(for:photo.theme,container:container) else { fatalError("render") }
            let color=CGColorSpace(name:CGColorSpace.sRGB)!
            let ctx=CGContext(data:nil,width:image.width,height:image.height,bitsPerComponent:8,bytesPerRow:image.width*4,space:color,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue|CGBitmapInfo.byteOrder32Big.rawValue)!
            ctx.draw(image,in:CGRect(x:0,y:0,width:image.width,height:image.height))
            let px=ctx.data!.bindMemory(to:UInt8.self,capacity:image.width*image.height*4)
            for i in stride(from:0,to:image.width*image.height*4,by:4) { for j in 0..<3 { precondition(px[i+j]<=112) } }
            let palette=WidgetEditorialPalette(theme:photo.theme)
            precondition(palette.ink == .white)
        }
        let photo=catalog.photos[0]
        let record=IntentionWidgetRecord(id:UUID(),text:"Synthetic QA",scope:"daily",scopeDate:Date(),quote:nil,aiGenerated:false,backgroundColor:photo.theme.backgroundColor,textColor:photo.theme.textColor,accentColor:nil,fontName:nil,widgetStyleID:photo.id,remotePhotoSHA256:photo.sha256)
        let encodedRecord=try JSONEncoder().encode(record)
        let decodedRecord=try JSONDecoder().decode(IntentionWidgetRecord.self,from:encodedRecord)
        precondition(decodedRecord.remotePhotoSHA256==photo.sha256)
        var legacyRecord=try JSONSerialization.jsonObject(with:encodedRecord) as! [String:Any]
        legacyRecord.removeValue(forKey:"remotePhotoSHA256")
        let oldRecord=try JSONDecoder().decode(IntentionWidgetRecord.self,from:JSONSerialization.data(withJSONObject:legacyRecord))
        precondition(oldRecord.remotePhotoSHA256==nil && oldRecord.widgetStyleID==photo.id)
        let bad=WidgetRemoteCatalog(schemaVersion:1,revision:1,photos:[photo,photo])
        let badData=try JSONEncoder().encode(bad); precondition(WidgetRemoteCatalog.decode(badData)==nil)
        let missing=ThemeData(backgroundColor:"#FFFFFF",textColor:"#000000",accentColor:nil,fontName:nil,styleID:photo.id,remotePhotoSHA256:String(repeating:"0",count:64))
        precondition(WidgetRemoteCatalog.image(for:missing,container:container)==nil)
        precondition(WidgetEditorialPalette(theme:missing).ink == .white)
        precondition(WidgetRemoteCatalog.decode(Data(repeating:0,count:WidgetRemoteCatalog.manifestLimit+1))==nil)
        precondition(!WidgetRemoteCatalog.isRemoteID("remote-photo-../../other"))
        let old=Data(##"{"backgroundColor":"#166534","textColor":"#FFFFFF","accentColor":"#86EFAC"}"##.utf8)
        let theme=try JSONDecoder().decode(ThemeData.self,from:old)
        precondition(theme.remotePhotoSHA256==nil && WidgetTheme.style(for:theme)=="forest")
        print("PASS 40 manifest/hash/image/cache/sRGB-render checks, duplicate/malformed/missing/oversize/path rejects, 18 bundled choices and old payload preserved")
    }
}
