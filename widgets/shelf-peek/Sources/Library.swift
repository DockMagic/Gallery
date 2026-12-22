import SwiftUI
import DockMagicKit
import AppKit

struct Volume: Codable, Identifiable {
    let id, title, author: String
    let year, cover: Int
    var tint = 0x236759
    var link: String { "https://openlibrary.org" + id }
    var jacket: String { "https://covers.openlibrary.org/b/id/\(cover)-M.jpg?default=false" }

    static func search(_ topic: String) -> String {
        let term = topic.lowercased().addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        return "https://openlibrary.org/search.json?q=subject%3A\(term)%20AND%20language%3Aeng&fields=key,title,author_name,first_publish_year,cover_i&limit=50&sort=random"
    }

    static func parse(_ data: Data, excluding: String?, now: Date = Date()) throws -> [Volume] {
        let root = try JSONSerialization.jsonObject(with: data) as? [String:Any]
        guard let docs = root?["docs"] as? [[String:Any]] else { throw URLError(.cannotParseResponse) }
        let latest = Calendar(identifier: .gregorian).component(.year, from: now)
        var seen = Set<String>()
        return docs.compactMap { d in
            guard let key = d["key"] as? String, key != excluding,
                  key.range(of: #"^/works/OL[0-9]+W$"#, options: .regularExpression) != nil,
                  let title = (d["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty,
                  let authors = d["author_name"] as? [String],
                  let author = authors.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }).first(where: { !$0.isEmpty }),
                  let year = d["first_publish_year"] as? Int, (1...latest).contains(year),
                  let cover = d["cover_i"] as? Int, cover > 0, seen.insert(key).inserted else { return nil }
            return Volume(id:key,title:title,author:author,year:year,cover:cover)
        }
    }

    static func pigment(_ image: NSImage) -> Int {
        guard let cg = image.cgImage(forProposedRect:nil,context:nil,hints:nil),
              cg.width > 10, cg.height > 10,
              let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:16,pixelsHigh:16,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),
              let context = NSGraphicsContext(bitmapImageRep:bitmap) else { return 0 }
        context.cgContext.draw(cg,in:CGRect(x:0,y:0,width:16,height:16))
        var bins = [Int:(CGFloat,CGFloat,CGFloat,CGFloat)]()
        for x in 0..<16 {
            for y in 0..<16 {
                guard let c = bitmap.colorAt(x:x,y:y) else {continue}
                let w = 0.08 + c.saturationComponent * c.brightnessComponent
                let k = c.saturationComponent < 0.14 ? 12 : Int(c.hueComponent*12)%12
                let b = bins[k] ?? (0,0,0,0)
                bins[k] = (b.0+w,b.1+w*c.redComponent,b.2+w*c.greenComponent,b.3+w*c.blueComponent)
            }
        }
        guard let b = bins.values.max(by: {$0.0<$1.0}) else {return 0}
        let scale = min(1,0.74*b.0/max(0.001,b.1,b.2,b.3))*220/b.0
        return (Int(22+b.1*scale)<<16) + (Int(22+b.2*scale)<<8) + Int(22+b.3*scale)
    }
}

struct CollectionState: Codable {
    var slot = 0
    var topic = "Mystery"
    var last: Volume?
    var saved = [Volume]()
    mutating func toggle(_ book: Volume) {
        if saved.contains(where: {$0.id == book.id}) { saved.removeAll {$0.id == book.id} }
        else { saved.insert(book,at:0) }
    }
}

@MainActor final class Library: ObservableObject {
    static let shared = Library()
    @Published var state = CollectionState()
    @Published var image: NSImage?
    @Published var busy = false
    @Published var ready = false
    @Published var message = ""
    private var started = false
    private var writing = false
    private var dirty = false
    func restore() async {
        guard !started else {return}
        started = true
        defer {ready = true}
        do {
            if let data = try await DM.dataGet("shelf.json") {
                state = try JSONDecoder().decode(CollectionState.self,from:data)
                if state.last != nil, let bytes = try await DM.dataGet("cover-\(state.slot).jpg") {
                    image = NSImage(data:bytes)
                }
            }
        } catch { message = "Couldn’t restore your library." }
    }
    func persist() async {
        dirty = true
        guard !writing else {return}
        writing = true
        while dirty {
            dirty = false
            do { try await DM.dataSet("shelf.json",JSONEncoder().encode(state)) }
            catch {message = "Couldn’t save changes locally."}
        }
        writing = false
    }
    func pick(_ topic:String) async {
        guard ready, !busy else {return}
        busy = true
        message = ""
        defer {busy = false}
        do {
            let r = try await DM.http(Volume.search(topic))
            guard r.status == 200 else {throw URLError(.badServerResponse)}
            let choices = try Volume.parse(r.body,excluding:state.last?.id).shuffled()
            for var book in choices.prefix(3) {
                let response = try await DM.http(book.jacket)
                guard response.status == 200, !response.truncated, let art = NSImage(data:response.body) else {continue}
                book.tint = Volume.pigment(art)
                guard book.tint != 0 else {continue}
                try await DM.dataSet("cover-\(1-state.slot).jpg",response.body)
                state.slot = 1-state.slot
                state.last = book
                state.topic = topic
                image = art
                await persist()
                return
            }
            message = "No new covered book found. Try another subject."
        } catch DMError.permissionDenied {message = "Allow catalogue and cover access to browse."}
        catch { message = "Couldn’t load a new book. Check your connection and retry." }
    }
    func open(_ book:Volume) {
        Task {
            do {try await DM.openURL(book.link)}
            catch { message = "Couldn’t open the page. Check link access." }
        }
    }
}
