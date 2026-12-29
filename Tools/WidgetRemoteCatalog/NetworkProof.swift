import Foundation
import SwiftUI

final class FixtureProtocol:URLProtocol {
    static var files:[String:(String,Data)] = [:]
    static var calls:[String]=[]
    static var offline=false
    override class func canInit(with request:URLRequest) -> Bool { true }
    override class func canonicalRequest(for request:URLRequest)->URLRequest { request }
    override func startLoading() {
        let path=request.url!.lastPathComponent
        Self.calls.append(path)
        precondition(request.value(forHTTPHeaderField:"X-User-Id")==nil && request.value(forHTTPHeaderField:"Authorization")==nil && request.value(forHTTPHeaderField:"Cookie")==nil)
        guard !Self.offline,let (mime,data)=Self.files[path] else {
            client?.urlProtocol(self,didFailWithError:URLError(.notConnectedToInternet));return
        }
        let response=HTTPURLResponse(url:request.url!,statusCode:200,httpVersion:"HTTP/1.1",headerFields:["Content-Type":mime,"Content-Length":String(data.count)])!
        client?.urlProtocol(self,didReceive:response,cacheStoragePolicy:.notAllowed)
        client?.urlProtocol(self,didLoad:data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
@main struct NetworkProof {
    @MainActor static func main() async throws {
        let input=URL(fileURLWithPath:CommandLine.arguments[1]),container=URL(fileURLWithPath:CommandLine.arguments[2])
        let data=try Data(contentsOf:input.appendingPathComponent("catalog.json"))
        let catalog=WidgetRemoteCatalog.decode(data)!
        FixtureProtocol.files["catalog.json"]=("application/json",data)
        for photo in catalog.photos.prefix(2) { FixtureProtocol.files[photo.sha256+".jpg"]=("image/jpeg",try Data(contentsOf:input.appendingPathComponent(photo.sha256+".jpg"))) }
        let config=URLSessionConfiguration.ephemeral
        config.protocolClasses=[FixtureProtocol.self]
        let service=WidgetRemotePhotoService(container:container,session:URLSession(configuration:config))
        await service.refresh()
        precondition(service.catalog==catalog)
        precondition(service.available.isEmpty)
        let first=catalog.photos[0],second=catalog.photos[1]
        await service.load(first)
        precondition(service.available==Set([first.id]))
        await service.load(first)
        precondition(FixtureProtocol.calls==["catalog.json",first.sha256+".jpg"])
        FixtureProtocol.files[second.sha256+".jpg"]=("image/jpeg",Data([1,2,3]))
        await service.load(second)
        precondition(!service.available.contains(second.id))
        FixtureProtocol.offline=true
        await service.refresh(force:true)
        precondition(service.failed && service.catalog==catalog)
        let restored=WidgetRemotePhotoService(container:container,session:URLSession(configuration:config))
        precondition(restored.catalog==catalog && restored.available==Set([first.id]))
        precondition(WidgetRemoteCatalog.image(for:first.theme,container:container) != nil)
        // A newly corrupted catalog must not suppress a network refresh for 24h.
        try WidgetRemoteCatalog.write(Data("invalid JSON".utf8),name:"catalog.json",container:container)
        let corrupt=WidgetRemotePhotoService(container:container,session:URLSession(configuration:config))
        precondition(corrupt.catalog==nil)
        FixtureProtocol.offline=false
        let before=FixtureProtocol.calls.count
        await corrupt.refresh()
        precondition(corrupt.catalog==catalog && FixtureProtocol.calls.count==before+1 && FixtureProtocol.calls.last=="catalog.json")
        print("PASS actual gallery service refresh/download/cache reuse, invalid bytes rejected, offline restore, corrupt recent catalog recovery and zero credentials")
    }
}
