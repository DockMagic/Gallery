import SwiftUI
import DockMagicKit
import Combine

final class Studio: ObservableObject {
    static let live = Studio()
    static let sample = Studio(preview:CollectionState())
    static let empty = Studio(preview:CollectionState(garden:Garden()))
    static let loading = Studio(preview:CollectionState(garden:Garden()),loading:true)
    static let shelf = Studio(preview:CollectionState(favorites:[
        .starter, Garden(stones:Array(Garden.starter.stones.prefix(2))),
        Garden(stones:[Garden.starter.stones[0]],strokes:[Garden.starter.strokes[0]]),
        Garden(strokes:[Garden.starter.strokes[2]])]))

    @Published private(set) var state: CollectionState
    @Published private(set) var ready = false
    @Published private(set) var failed = false
    @Published var message = ""
    @Published var exporting = false
    @Published private(set) var marks: CGImage?
    private var rendering: Task<CGImage?,Never>?
    private var revision = 0
    private(set) var undoStack: [Garden] = []
    private var saving = false
    private var pending = false
    private let key = "sand-rake-v1.json"

    init(preview: CollectionState? = nil, loading: Bool = false) {
        state = preview ?? CollectionState(garden: Garden())
        if let preview {
            marks = Drawing.marks(preview.garden)
            ready = !loading
        } else {
            Task { @MainActor in await load() }
        }
    }
    @MainActor func load() async {
        guard !ready else { return }
        failed = false
        do {
            let data = try await DM.dataGet(key)
            let loaded = try data.map(CollectionState.read) ?? CollectionState()
            state = loaded
            marks = await Task.detached { Drawing.marks(loaded.garden) }.value
            ready = true
        } catch { failed = true }
    }
    func save() {
        guard ready else { return }
        pending = true
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            while pending {
                pending = false
                do {
                    try await DM.dataSet(key,JSONEncoder().encode(state))
                } catch { message = "Couldn’t save changes. Try again." }
            }
            saving = false
        }
    }
    func select(_ tool: Int) {
        message = ""
        state.tool = tool
        save()
    }
    func update(_ garden: Garden, record: Bool = true) {
        guard garden != state.garden else { return }
        if record {
            undoStack.append(state.garden)
            if undoStack.count > 12 { undoStack.removeFirst() }
        }
        let old = state.garden
        revision += 1
        let token = revision
        if garden.strokes.isEmpty {
            rendering?.cancel()
            rendering = nil
            marks = nil
        } else if rendering == nil && garden.stones == old.stones &&
                    garden.strokes.count == old.strokes.count+1 && garden.strokes.starts(with:old.strokes),
                  let last = garden.strokes.last {
            marks = Drawing.marks(Garden(stones:garden.stones,strokes:[last]),underlay:marks)
        } else {
            rendering?.cancel()
            let job = Task.detached(priority:.userInitiated) { Drawing.marks(garden) }
            rendering = job
            Task { @MainActor in
                let result = await job.value
                if revision == token { marks = result; rendering = nil }
            }
        }
        state.garden = garden
        message = ""
        save()
    }
    func undo() {
        if let g = undoStack.popLast() { update(g,record:false) }
    }
    func keep() { state.keep(); save() }
    func forget(_ i: Int) { state.favorites.remove(at:i); save() }
    func export() {
        guard !exporting else { return }
        exporting = true
        message = ""
        let g = state.garden
        Task { @MainActor in
            defer { exporting = false }
            do {
                let png = await Task.detached { Drawing.png(g) }.value
                guard let data = png else { throw CocoaError(.fileWriteUnknown) }
                try await DM.saveFile(name:"Sand Rake.png",data:data)
                message = "Picture saved."
            } catch DMError.cancelled {
            } catch DMError.permissionDenied {
                message = "Allow file saving to export a picture."
            } catch { message = "Couldn’t save the picture. Try again." }
        }
    }
}
