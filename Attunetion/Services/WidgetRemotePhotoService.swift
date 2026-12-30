import Foundation
import SwiftUI
import Combine

/// The only network owner: the app's settings gallery. No user ID, token,
/// cookies, intention, analytics, or widget-refresh request leaves the device.
@MainActor final class WidgetRemotePhotoService: ObservableObject {
    @Published private(set) var catalog = WidgetRemoteCatalog.cached()
    @Published private(set) var available: Set<String> = []
    @Published private(set) var refreshing = false
    @Published private(set) var failed = false
    private var active: Set<String> = []
    private var lastAttempt: Date?
    private let session: URLSession
    private let container: URL?
    init(container:URL?=nil,session:URLSession?=nil) {
        self.container=container
        self.catalog=WidgetRemoteCatalog.cached(container:container)
        let configuration=URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies=false
        configuration.httpCookieStorage=nil
        configuration.urlCredentialStorage=nil
        configuration.httpMaximumConnectionsPerHost=3
        configuration.timeoutIntervalForRequest=12
        configuration.timeoutIntervalForResource=20
        configuration.urlCache=nil
        self.session=session ?? URLSession(configuration:configuration,delegate:NoRedirect(),delegateQueue:nil)
    }
    private enum FetchError:Error {case notFound}
    // Never scan/hash every cached photo at gallery initialization. A visible
    // row (or the selected cloud-synced photo) checks each file on demand.
    private final class NoRedirect: NSObject,URLSessionTaskDelegate {
        func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,
                        completionHandler:@escaping (URLRequest?)->Void) { completionHandler(nil) }
    }
    private func fetch(_ url:URL,limit:Int,mime:String) async throws -> Data {
        let v1Catalog=WidgetRemoteCatalog.base.appendingPathComponent("catalog.json")
        let imageName=url.lastPathComponent
        let image = mime=="image/jpeg" && imageName.hasSuffix(".jpg") && WidgetRemoteCatalog.isSHA(String(imageName.dropLast(4))) && url==WidgetRemoteCatalog.base.appendingPathComponent(imageName)
        guard url.scheme=="https",url.host==WidgetRemoteCatalog.base.host,
              image || (mime=="application/json" && (url==v1Catalog || url==WidgetRemoteCatalog.catalogV2URL)) else {throw URLError(.badURL)}
        var request=URLRequest(url:url)
        request.setValue(mime,forHTTPHeaderField:"Accept")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (bytes,response)=try await session.bytes(for:request)
        guard let http=response as? HTTPURLResponse,http.url==url else {throw URLError(.badServerResponse)}
        if http.statusCode==404 {throw FetchError.notFound}
        guard http.statusCode==200,http.mimeType==mime,response.expectedContentLength<=Int64(limit) else {throw URLError(.badServerResponse)}
        var data=Data()
        for try await byte in bytes {
            guard data.count<limit else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        return data
    }
    func refresh(force:Bool=false) async {
        guard !refreshing else { return }
        let now=Date()
        if !force {
            if let lastAttempt,now.timeIntervalSince(lastAttempt)<60 { return }
            // A fresh legacy cache must not delay the first v2 probe after an app upgrade.
            if let catalog,catalog.schemaVersion==2,WidgetRemoteCatalog.freshCache(catalog,now:now,container:container) {return}
        }
        refreshing=true;lastAttempt=now;failed=false
        defer { refreshing=false }
        do {
            let bytes:Data,expectedSchema:Int
            do {
                bytes=try await fetch(WidgetRemoteCatalog.catalogV2URL,limit:WidgetRemoteCatalog.manifestLimit,mime:"application/json");expectedSchema=2
            } catch FetchError.notFound {
                // Only an actual 404 allows an initial legacy catalog. A v2
                // cache/marker, malformed 200, network/403/5xx never downgrades.
                guard catalog?.schemaVersion != 2,!WidgetRemoteCatalog.hasV2Cache(container:container) else {throw URLError(.cannotDecodeContentData)}
                bytes=try await fetch(WidgetRemoteCatalog.base.appendingPathComponent("catalog.json"),limit:WidgetRemoteCatalog.legacyManifestLimit,mime:"application/json");expectedSchema=1
            }
            guard let next=WidgetRemoteCatalog.decode(bytes),next.schemaVersion==expectedSchema,
                  catalog?.accepts(next) != false,WidgetRemoteCatalog.acceptsPersisted(next,bytes:bytes,container:container) else {throw URLError(.cannotDecodeContentData)}
            try WidgetRemoteCatalog.storeCatalog(bytes,catalog:next,container:container)
            catalog=next;available.formIntersection(Set(next.photos.map(\.id)))
        } catch { if !Task.isCancelled { failed=true } }
    }
    func load(_ photo:WidgetRemotePhoto) async {
        guard catalog?.photos.contains(photo)==true else {return}
        if WidgetRemoteCatalog.cacheContains(photo,container:container) {available.insert(photo.id);return}
        available.remove(photo.id)
        // List rows are lazy; at most three active downloads. A tap during a
        // preview download waits for that verified file rather than racing it.
        while active.contains(photo.id) || active.count >= 3 {
            guard !Task.isCancelled else { return }
            try? await Task.sleep(nanoseconds:150_000_000)
            if available.contains(photo.id) { return }
        }
        guard !Task.isCancelled,catalog?.photos.contains(photo)==true else { return }
        active.insert(photo.id)
        defer { active.remove(photo.id) }
        do {
            let bytes=try await fetch(WidgetRemoteCatalog.base.appendingPathComponent(photo.sha256+".jpg"),limit:WidgetRemoteCatalog.imageLimit,mime:"image/jpeg")
            guard WidgetRemoteCatalog.verify(bytes,photo:photo) else { throw URLError(.cannotDecodeContentData) }
            try WidgetRemoteCatalog.write(bytes,name:photo.sha256+".jpg",container:container)
            available.insert(photo.id)
        } catch { /* retry only on a deliberate new row appearance or user tap */ }
    }
}
