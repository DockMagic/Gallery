import AppKit
import DockMagicKit
import SwiftUI

struct AtollBuilder: DockWidget {
    let id = "atoll-builder"
    let name = "Atoll Builder"
    let symbol = "island"
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:710,height:640)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Storm","Finished","Album","Guide","New game"] }
    func tile(_ c: TileContext) -> some View { IslandTile(c:c) }
    func popup(_ c: PopupContext) -> some View { IslandPopup(c:c) }
}

@MainActor
final class Harbor: ObservableObject {
    enum Phase { case loading, playing, failed }
    static let shared = Harbor()
    @Published private(set) var phase = Phase.loading
    @Published private(set) var game = Voyage(Logbook.today())!
    @Published private(set) var atlas = Atlas(run:.today())
    @Published private(set) var saveFailed = false
    @Published private(set) var pictures: [Int:Data] = [:]
    private var writer: Task<Void,Never>?
    private let key = "atoll-v1"
    init() { load() }

    func load() {
        phase = .loading
        Task {
            do {
                let saved = try await DM.storageGet(key)
                let data = try saved.map(Atlas.read) ?? Atlas(run:.today())
                guard let v = Voyage(data.run) else { throw CocoaError(.coderReadCorrupt) }
                atlas = data
                game = v
                phase = .playing
                for entry in data.best {
                    if let bytes = try? await DM.dataGet(entry.file), atlas.best.contains(entry) {
                        pictures[entry.seed] = bytes
                    }
                }
            } catch { phase = .failed }
        }
    }

    static func picture(_ v: Voyage) -> Data? {
        guard DMResources.image("sea.jpg") != nil, Set(v.board.values).allSatisfy({
            DMResources.image("isle\($0.rawValue).png") != nil
        }) else { return nil }
        return renderPNG(v)
    }

    static func renderPNG(_ v: Voyage) -> Data? {
        let renderer = ImageRenderer(content:Chart(game:v).frame(width:460,height:440))
        renderer.scale = 2
        guard let image = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])
    }

    func apply(_ v: Voyage) {
        guard phase == .playing else { return }
        game = v
        atlas.record(v)
        save()
    }
    func save() {
        let snapshot = atlas, prior = writer
        writer = Task {
            await prior?.value
            do {
                try await DM.storageSet(key, snapshot.encoded())
                let keep = Set(snapshot.best.map(\.seed))
                for id in pictures.keys where !keep.contains(id) {
                    try await DM.dataSet("island-\(id).png",nil)
                    pictures[id] = nil
                }
                for entry in snapshot.best where pictures[entry.seed] == nil || entry == snapshot.run {
                    guard let v = Voyage(entry), let png = Self.picture(v) else { throw CocoaError(.fileWriteUnknown) }
                    try await DM.dataSet(entry.file,png)
                    pictures[entry.seed] = png
                }
                saveFailed = false
            } catch { saveFailed = true }
        }
    }
}

func sampleGame(_ state: PreviewState, _ example: String?) -> Voyage {
    if state == .empty || state == .loading || state == .failed { return .example(0) }
    switch example {
    case "Finished": return .example(24)
    case "Storm": return .example(10)
    default: return .example()
    }
}

struct IslandTile: View {
    let c: TileContext
    @ObservedObject private var model = Harbor.shared
    var body: some View {
        let v = c.isPreview ? sampleGame(c.previewState,c.previewExample) : model.game
        let loading = c.isPreview ? c.previewState == .loading : model.phase == .loading
        let failed = c.isPreview ? c.previewState == .failed : model.phase == .failed
        let s = min(c.size.width,c.size.height)
        let outline = RoundedRectangle(cornerRadius:s*0.23,style:.continuous)
        ZStack {
            if loading || failed {
                Sea()
                if failed {
                    Image(systemName:"cloud.bolt.rain.fill").font(.system(size:s*0.5)).foregroundStyle(Color.saffron)
                } else {
                    Compass().frame(width:s*0.78,height:s*0.78)
                }
            } else { Miniature(game:v) }
        }
        .clipShape(outline)
        .overlay(outline.strokeBorder(c.isPopupOpen ? Color.saffron : .parchment.opacity(c.isHovered ? 1:0.52),lineWidth:c.isPopupOpen ? 2.4 : c.isHovered ? 1.8:0.8))
        .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.08:0)
        .scaleEffect(c.isPressed ? 0.91:1)
        .padding(max(1,s*0.036))
        .frame(width:c.size.width,height:c.size.height)
        .tileValue(loading ? "Preparing island" : failed ? "Open to retry" : "\(v.score) points, \(v.left) tiles left")
    }
}
