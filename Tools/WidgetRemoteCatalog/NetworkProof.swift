import Foundation
import SwiftUI

final class FixtureProtocol:URLProtocol {
    static var files:[String:(String,Data)] = [:]
    static var status:[String:Int]=[:]
    static var calls:[String]=[]
    static var offline=false
    override class func canInit(with request:URLRequest) -> Bool { true }
    override class func canonicalRequest(for request:URLRequest)->URLRequest { request }
    override func startLoading() {
        let path=request.url!.path
        Self.calls.append(path)
        precondition(request.value(forHTTPHeaderField:"X-User-Id")==nil && request.value(forHTTPHeaderField:"Authorization")==nil && request.value(forHTTPHeaderField:"Cookie")==nil)
        guard !Self.offline else {client?.urlProtocol(self,didFailWithError:URLError(.notConnectedToInternet));return}
        let file=Self.files[path],status=Self.status[path] ?? (file==nil ? 404:200)
        let response=HTTPURLResponse(url:request.url!,statusCode:status,httpVersion:"HTTP/1.1",headerFields:["Content-Type":file?.0 ?? "application/json","Content-Length":String(file?.1.count ?? 0)])!
        client?.urlProtocol(self,didReceive:response,cacheStoragePolicy:.notAllowed)
        if let file {client?.urlProtocol(self,didLoad:file.1)}
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
@main struct NetworkProof {
    @MainActor static func main() async throws {
        let input=URL(fileURLWithPath:CommandLine.arguments[1]),container=URL(fileURLWithPath:CommandLine.arguments[2])
        let data=try Data(contentsOf:input.appendingPathComponent("catalog.json")),legacy=WidgetRemoteCatalog.decode(data)!
        let v1=WidgetRemoteCatalog.base.appendingPathComponent("catalog.json").path,v2=WidgetRemoteCatalog.catalogV2URL.path
        func imagePath(_ p:WidgetRemotePhoto)->String {WidgetRemoteCatalog.base.appendingPathComponent(p.sha256+".jpg").path}
        FixtureProtocol.files[v1]=("application/json",data)
        for p in legacy.photos.prefix(2) {FixtureProtocol.files[imagePath(p)]=("image/jpeg",try Data(contentsOf:input.appendingPathComponent(p.sha256+".jpg")))}
        let config=URLSessionConfiguration.ephemeral;config.protocolClasses=[FixtureProtocol.self]
        func service()->WidgetRemotePhotoService {WidgetRemotePhotoService(container:container,session:URLSession(configuration:config))}
        func exactCalls(_ expected:[String],after:Int) {precondition(Array(FixtureProtocol.calls.dropFirst(after))==expected)}
        let first=legacy.photos[0],second=legacy.photos[1]
        let s=service();await s.refresh();precondition(s.catalog==legacy && s.available.isEmpty);exactCalls([v2,v1],after:0)
        await s.load(first);precondition(s.available==Set([first.id]));await s.load(first);exactCalls([v2,v1,imagePath(first)],after:0)
        FixtureProtocol.files[imagePath(second)]=("image/jpeg",Data([1,2,3]));await s.load(second);precondition(!s.available.contains(second.id))
        FixtureProtocol.offline=true;let offlineStart=FixtureProtocol.calls.count;await s.refresh(force:true);precondition(s.failed && s.catalog==legacy);exactCalls([v2],after:offlineStart)
        let restored=service();precondition(restored.catalog==legacy && restored.available.isEmpty)
        let beforeLocal=FixtureProtocol.calls.count;await restored.load(first);precondition(restored.available==Set([first.id]));exactCalls([],after:beforeLocal)
        precondition(WidgetRemoteCatalog.image(for:first.theme,container:container) != nil)
        try WidgetRemoteCatalog.write(Data("invalid JSON".utf8),name:"catalog.json",container:container)
        var corrupt=service();precondition(corrupt.catalog==nil);FixtureProtocol.offline=false
        let beforeCorrupt=FixtureProtocol.calls.count;await corrupt.refresh();precondition(corrupt.catalog==legacy);exactCalls([v2,v1],after:beforeCorrupt)
        // 600 synthetic metadata-only rows; no fabricated image is loaded or
        // published. All 40 original public records retained byte-equivalent.
        let expansion=(1...600).map {i in WidgetRemotePhoto(id:String(format:"remote-photo-expansion-%04d",i),name:"Synthetic photo \(i)",category:i%2==0 ? "Forest":"Water",localizedNames:nil,sha256:String(format:"%064llx",Int64(i)),byteLength:1234,width:768,height:768)}
        let full=WidgetRemoteCatalog(schemaVersion:2,revision:1,photos:legacy.photos+expansion,localizedCategories:["Forest":["nl":"Bos"]])
        let encoded=try JSONEncoder().encode(full);precondition(encoded.count<WidgetRemoteCatalog.manifestLimit && WidgetRemoteCatalog.decode(encoded)==full)
        precondition(full.photos.count==640 && full.filteredPhotos(query:"Synthetic photo",category:"Forest").count==300 && full.filteredPhotos(query:"Synthetic photo 600",category:nil).count==1)
        precondition(full.categories.contains("Forest"))
        FixtureProtocol.files[v2]=("application/json",encoded)
        // Cold app upgrade: the legacy cache is recent and valid, but the first
        // non-forced gallery opening still probes v2 (no 24-hour upgrade delay).
        corrupt=service();precondition(corrupt.catalog==legacy && WidgetRemoteCatalog.freshCache(legacy,now:Date(),container:container))
        let beforeUpgrade=FixtureProtocol.calls.count;await corrupt.refresh()
        precondition(corrupt.catalog==full && corrupt.available.isEmpty);exactCalls([v2],after:beforeUpgrade)
        await corrupt.load(first);precondition(corrupt.available==Set([first.id]));exactCalls([v2],after:beforeUpgrade)
        precondition(WidgetRemoteCatalog.read("catalog.json",limit:WidgetRemoteCatalog.legacyManifestLimit,container:container)==data)
        precondition(WidgetRemoteCatalog.cached(container:container)==full)
        let freshV2=service(),beforeFreshV2=FixtureProtocol.calls.count;await freshV2.refresh();precondition(freshV2.catalog==full);exactCalls([],after:beforeFreshV2)
        // No v1 fallback on 404 once v2 has been accepted, or on malformed 200/403/503.
        for code in [404,403,503,200] {
            FixtureProtocol.status[v2]=code;FixtureProtocol.files[v2]=("application/json",Data("bad JSON".utf8))
            let start=FixtureProtocol.calls.count;await corrupt.refresh(force:true);precondition(corrupt.failed && corrupt.catalog==full);exactCalls([v2],after:start)
        }
        FixtureProtocol.status[v2]=nil;FixtureProtocol.files[v2]=("application/json",encoded)
        // Corrupt primary, use verified backup immediately, then refresh both.
        try WidgetRemoteCatalog.write(Data("bad".utf8),name:WidgetRemoteCatalog.v2CacheName,container:container)
        let repair=service();precondition(repair.catalog==full && repair.available.isEmpty)
        let beforeRepair=FixtureProtocol.calls.count;await repair.refresh();precondition(!repair.failed && repair.catalog==full);exactCalls([v2],after:beforeRepair)
        // Both corrupted: no silent downgrade, preserve selected photo bytes and recover v2 only.
        try WidgetRemoteCatalog.write(Data("bad".utf8),name:WidgetRemoteCatalog.v2CacheName,container:container)
        try WidgetRemoteCatalog.write(Data("bad".utf8),name:WidgetRemoteCatalog.v2BackupName,container:container)
        let hold=service();precondition(hold.catalog==nil && WidgetRemoteCatalog.image(for:first.theme,container:container) != nil)
        FixtureProtocol.status[v2]=404;let beforeHold=FixtureProtocol.calls.count;await hold.refresh(force:true);precondition(hold.failed && hold.catalog==nil);exactCalls([v2],after:beforeHold)
        FixtureProtocol.status[v2]=nil;await hold.refresh(force:true);precondition(hold.catalog==full && !hold.failed)
        // If both metadata files disappear but the v2 seen marker survives,
        // an old v1 cache must not become the active catalog.
        for name in [WidgetRemoteCatalog.v2CacheName,WidgetRemoteCatalog.v2BackupName] {
            let url=WidgetRemoteCatalog.safeFile(name,container:container)!
            try FileManager.default.removeItem(at:url)
        }
        let markerHold=service();precondition(markerHold.catalog==nil && WidgetRemoteCatalog.hasV2Cache(container:container))
        FixtureProtocol.status[v2]=404;let markerStart=FixtureProtocol.calls.count;await markerHold.refresh(force:true)
        precondition(markerHold.failed && markerHold.catalog==nil);exactCalls([v2],after:markerStart)
        FixtureProtocol.status[v2]=nil;await markerHold.refresh(force:true);precondition(markerHold.catalog==full)
        // Prevent rollback, ID rebind, duplicate and oversized catalogs.
        let conflict=WidgetRemoteCatalog(schemaVersion:2,revision:2,photos:Array(full.photos.dropFirst()))
        let conflicting=try JSONEncoder().encode(conflict);FixtureProtocol.files[v2]=("application/json",conflicting)
        await hold.refresh(force:true);precondition(hold.failed && hold.catalog==full)
        let duplicated=WidgetRemoteCatalog(schemaVersion:2,revision:2,photos:full.photos+[first]);let duplicatedData=try JSONEncoder().encode(duplicated);precondition(WidgetRemoteCatalog.decode(duplicatedData)==nil)
        let extra=(601...681).map{i in WidgetRemotePhoto(id:"remote-photo-expansion-\(i)",name:"More",category:"Water",localizedNames:nil,sha256:String(format:"%064llx",Int64(i)),byteLength:1234,width:768,height:768)}
        let excessive=WidgetRemoteCatalog(schemaVersion:2,revision:2,photos:full.photos+extra);let excessiveData=try JSONEncoder().encode(excessive);precondition(WidgetRemoteCatalog.decode(excessiveData)==nil)
        let oversizedLegacy=WidgetRemoteCatalog(schemaVersion:1,revision:2,photos:Array(full.photos.prefix(81)));let oversizedLegacyData=try JSONEncoder().encode(oversizedLegacy);precondition(WidgetRemoteCatalog.decode(oversizedLegacyData)==nil)
        precondition(WidgetRemoteCatalog.decode(Data(repeating:0,count:WidgetRemoteCatalog.manifestLimit+1))==nil)
        let fresh=URL(fileURLWithPath:container.path+"-fresh")
        let new=WidgetRemotePhotoService(container:fresh,session:URLSession(configuration:config))
        FixtureProtocol.status[v2]=403;let denied=FixtureProtocol.calls.count;await new.refresh();precondition(new.failed && new.catalog==nil);exactCalls([v2],after:denied)
        // A cold nil catalog must retain exact accepted prior bindings/revision.
        let rev2=WidgetRemoteCatalog(schemaVersion:2,revision:2,photos:full.photos,localizedCategories:full.localizedCategories)
        let rev2Bytes=try JSONEncoder().encode(rev2)
        FixtureProtocol.status[v2]=nil;FixtureProtocol.files[v2]=("application/json",rev2Bytes)
        await hold.refresh(force:true);precondition(hold.catalog==rev2 && !hold.failed)
        for name in [WidgetRemoteCatalog.v2CacheName,WidgetRemoteCatalog.v2BackupName] {
            try WidgetRemoteCatalog.write(Data("corrupt".utf8),name:name,container:container)
        }
        let cold=service();precondition(cold.catalog==nil)
        let removed=WidgetRemoteCatalog(schemaVersion:2,revision:3,photos:Array(rev2.photos.dropFirst()))
        let changed=WidgetRemotePhoto(id:first.id,name:first.name,category:first.category,localizedNames:first.localizedNames,sha256:String(repeating:"f",count:64),byteLength:first.byteLength,width:first.width,height:first.height)
        let rebound=WidgetRemoteCatalog(schemaVersion:2,revision:3,photos:[changed]+Array(rev2.photos.dropFirst()))
        for invalid in [encoded,try JSONEncoder().encode(removed),try JSONEncoder().encode(rebound)] {
            FixtureProtocol.files[v2]=("application/json",invalid);let start=FixtureProtocol.calls.count;await cold.refresh(force:true)
            precondition(cold.failed && cold.catalog==nil);exactCalls([v2],after:start)
            precondition(WidgetRemoteCatalog.image(for:first.theme,container:container) != nil)
        }
        FixtureProtocol.files[v2]=("application/json",rev2Bytes);await cold.refresh(force:true);precondition(cold.catalog==rev2 && !cold.failed)
        // Damaged durable pin plus damaged copies is a hard hold, not blind reset.
        let marker=WidgetRemoteCatalog.safeFile(WidgetRemoteCatalog.v2SeenName,container:container)!
        try Data("corrupt pin".utf8).write(to:marker,options:.atomic)
        let pinLost=service();precondition(pinLost.catalog==nil)
        await pinLost.refresh(force:true);precondition(pinLost.failed && pinLost.catalog==nil)
        print("PASS actual service 640 rows/\(encoded.count) metadata bytes; v1 only literal404 fallback, immutable upgrade, lazy selected file/cache, offline/damaged recent catalog recovery, durable cold v2 rollback/rebind/omission/corrupt-pin holds and no downgrade/conflict/oversize/credential")
    }
}
