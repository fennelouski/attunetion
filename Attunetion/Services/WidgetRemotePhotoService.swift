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
        updateAvailable()
    }
    private func updateAvailable() {
        available=Set((catalog?.photos ?? []).filter { WidgetRemoteCatalog.cacheContains($0,container:container) }.map(\.id))
    }
    private final class NoRedirect: NSObject,URLSessionTaskDelegate {
        func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,
                        completionHandler:@escaping (URLRequest?)->Void) { completionHandler(nil) }
    }
    private func fetch(_ url:URL,limit:Int,mime:String) async throws -> Data {
        guard url.scheme=="https",url.host==WidgetRemoteCatalog.base.host,url.absoluteString.hasPrefix(WidgetRemoteCatalog.base.absoluteString) else { throw URLError(.badURL) }
        var request=URLRequest(url:url)
        request.setValue(mime,forHTTPHeaderField:"Accept")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (bytes,response)=try await session.bytes(for:request)
        guard let http=response as? HTTPURLResponse,http.statusCode==200,http.url==url,
              http.mimeType==mime,response.expectedContentLength<=Int64(limit) else { throw URLError(.badServerResponse) }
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
            if catalog != nil,let file=WidgetRemoteCatalog.safeFile("catalog.json",container:container),
               let modified=try? file.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate,
               now.timeIntervalSince(modified)>=0,now.timeIntervalSince(modified)<86400 { return }
        }
        refreshing=true;lastAttempt=now;failed=false
        defer { refreshing=false }
        do {
            let bytes=try await fetch(WidgetRemoteCatalog.base.appendingPathComponent("catalog.json"),limit:WidgetRemoteCatalog.manifestLimit,mime:"application/json")
            guard let next=WidgetRemoteCatalog.decode(bytes) else { throw URLError(.cannotDecodeContentData) }
            if let prior=catalog {
                guard next.revision >= prior.revision,
                      next.revision != prior.revision || next==prior,
                      prior.photos.allSatisfy({ old in next.photos.contains(where: { $0.id==old.id && $0.sha256==old.sha256 }) })
                else { throw URLError(.cannotDecodeContentData) }
            }
            try WidgetRemoteCatalog.write(bytes,name:"catalog.json",container:container)
            catalog=next;updateAvailable()
        } catch { if !Task.isCancelled { failed=true } }
    }
    func load(_ photo:WidgetRemotePhoto) async {
        guard catalog?.photos.contains(photo)==true,!available.contains(photo.id) else { return }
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
