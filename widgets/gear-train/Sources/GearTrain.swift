import SwiftUI
import Combine
import DockMagicKit

struct GearTrain: DockWidget {
    let id = "gear-train"
    let name = "Gear Train"
    let symbol = "gearshape.2"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:700,height:680)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Jammed","Free build","Solved","Compound","Level picker","Hint"] }
    func tile(_ c: TileContext) -> some View { MachineTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Bench(c:c) }
}

enum Load { case loading, failed, ready, unsaved }

@MainActor final class Cabinet: ObservableObject {
    static let shared = Cabinet()
    @Published private(set) var book = Workshop()
    @Published private(set) var status: Load = .loading
    private let key = "gear-train.workshop"
    private var busy = false
    private var revision = 0
    private var loading = false

    func load() async {
        guard !busy, !loading, status == .loading || status == .failed else { return }
        loading = true
        defer { loading = false }
        do {
            book = try Workshop.read(try await DM.storageGet(key))
            status = .ready
        } catch { status = .failed }
    }
    func store(_ value: Workshop) {
        guard status == .ready || status == .unsaved else { return }
        book = value
        revision &+= 1
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                while true {
                    let writing = revision
                    try await DM.storageSet(key,book.encoded())
                    if writing == revision { break }
                }
                status = .ready
            } catch { status = .unsaved }
        }
    }
    func face(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> (Workshop,Load) {
        guard preview else { return (book,status) }
        var demo = Workshop()
        switch state {
        case .loading: return (demo,.loading)
        case .failed: return (demo,.failed)
        case .empty: return (demo,.ready)
        default: break
        }
        switch example {
        case "Jammed":
            demo.go(20)
            demo.change([Wheel(14,10,16),Wheel(6,10,8,true),Wheel(14,10,24,true)])
        case "Free build":
            demo.go(20)
            demo.change(Challenge.levels[0].solution + [Wheel(20,2,8),Wheel(20,18,8)])
        case "Level picker":
            demo.go(19)
            demo.completed = [0,1,2,3]
        case "Hint":
            demo.change(Array(demo.kit.solution.prefix(1)))
        case "Solved": demo.change(demo.kit.solution)
        case "Compound":
            demo.go(13)
            demo.change(demo.kit.solution)
        default:
            demo.go(2)
            demo.change(Array(demo.kit.solution.prefix(2)))
        }
        return (demo,.ready)
    }
}
