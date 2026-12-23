import DockMagicKit
import SwiftUI
import Combine

struct CutPlanner: DockWidget {
    let id = "cut-planner"
    let name = "Cut Planner"
    let symbol = "ruler"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Oversize","Narrow stock"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:720,height:700)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View {
        PlannerTile(c:c, model: Bench.forView(c.isPreview,c.previewState,c.previewExample))
    }
    func popup(_ c: PopupContext) -> some View {
        PlannerPopup(model:Bench.forView(c.isPreview,c.previewState,c.previewExample))
    }
}

final class Bench: ObservableObject {
    enum Phase { case loading, ready, failed }
    static let shared = Bench()
    @Published private(set) var job: Job
    @Published private(set) var phase: Phase
    @Published var unsaved = false
    @Published var notice = ""
    @Published var page = 0
    @Published var removed: (Int,Part)?
    @Published var exporting = false
    private(set) var plan: LayoutPlan
    let preview: Bool
    private let key = "cut-planner.job"
    private var busy = false
    private var pending: String?
    private var writing = false

    init(_ value:Job = Job(), _ status:Phase = .loading, preview:Bool = false) {
        job = value
        plan = LayoutPlan(value)
        phase = status
        self.preview = preview
    }
    static func forView(_ preview:Bool, _ state:PreviewState?, _ example:String?) -> Bench {
        guard preview else { return shared }
        if state == .loading { return Bench(preview:true) }
        if state == .failed { return Bench(Job(),.failed,preview:true) }
        if state == .empty { return Bench(Job(),.ready,preview:true) }
        var job = Job(length:"96",width:"48",blade:"1/8",parts:[
            Part(name:"Side",length:"34",width:"22",quantity:"2",grain:true),
            Part(name:"Top",length:"26",width:"22",quantity:"2"),
            Part(name:"Shelf",length:"25",width:"16",quantity:"8"),
            Part(name:"Rail",length:"36",width:"5",quantity:"3",grain:true)
        ])
        if example == "Oversize" { job.parts[2].length = "108" }
        if example == "Narrow stock" {
            job = Job(length:"1000000",width:"120",blade:"1/8",parts:[
                Part(name:"Long strip",length:"999999 1/64",width:"110",quantity:"1000",grain:true)
            ])
        }
        job.parts[0].toggle(0,comma:job.comma)
        return Bench(job,.ready,preview:true)
    }
    @MainActor func load(retry:Bool = false) async {
        guard !preview, !busy, phase == .loading || (retry && phase == .failed) else { return }
        busy = true
        phase = .loading
        defer { busy = false }
        do {
            if let saved = try await DM.storageGet(key) {
                let value = try Job.restore(saved)
                job = value
                plan = LayoutPlan(value)
            }
            phase = .ready
        } catch { phase = .failed }
    }
    var done: Int {
        plan.sheets.reduce(0) { $0 + $1.pieces.filter { job.parts[$0.row].isCut($0.copy,comma:job.comma) }.count }
    }
    var warning: Bool { !plan.issues.isEmpty || unsaved || (plan.stockIssue != nil && (!job.length.isEmpty || !job.width.isEmpty)) }

    func change(repack: Bool = true, _ edit:(inout Job)->Void) {
        guard phase == .ready, !preview else { return }
        var next = job
        edit(&next)
        guard next != job else { return }
        next.modified = Date()
        next.decimalComma = next.comma
        guard let data = try? next.encoded() else {
            notice = "Storage limit reached. Shorten the entry."
            return
        }
        if repack { plan = LayoutPlan(next) }
        job = next
        page = min(page,max(0,plan.sheets.count-1))
        notice = ""
        pending = data
        save()
    }
    func save() {
        guard !writing, pending != nil else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while let data = pending {
                pending = nil
                do {
                    try await DM.storageSet(key,data)
                    unsaved = false
                } catch {
                    if pending == nil {
                        pending = data
                        unsaved = true
                        return
                    }
                }
            }
        }
    }
    func edit(_ id:UUID, _ edit:(inout Part)->Void) {
        change { value in
            if let i = value.parts.firstIndex(where: { $0.id == id }) { edit(&value.parts[i]) }
        }
    }
    func mark(_ piece: Piece) {
        guard job.parts.indices.contains(piece.row) else { return }
        change(repack:false) { job in
            let comma = job.comma
            job.parts[piece.row].toggle(piece.copy,comma:comma)
        }
    }
    func export() {
        guard !exporting, !preview else { return }
        exporting = true
        let bytes = Data(job.csv.utf8)
        Task { @MainActor in
            defer { exporting = false }
            do {
                try await DM.saveFile(name:"Cut Planner.csv",data:bytes)
                notice = "CSV saved"
            } catch DMError.cancelled { notice = "" }
            catch DMError.permissionDenied { notice = "Allow file saving to export CSV." }
            catch { notice = "Couldn’t save CSV. Try again." }
        }
    }
}
