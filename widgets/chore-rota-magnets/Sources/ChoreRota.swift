import DockMagicKit
import SwiftUI

struct ChoreRota: DockWidget {
    let id = "chore-rota"
    let name = "Chore Rota"
    let symbol = "checklist"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Long names","People","Busy day","First chore","Swap turns","Edit rota"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:502,height:566)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { RotaTile(c:c) }
    func popup(_ c: PopupContext) -> some View { RotaPopup(c:c) }
}

enum Face { case board, setup, loading, failed }
struct Snapshot {
    let rota: Rota
    let today: Int
    let face: Face
    init(_ model: Kitchen, _ preview: Bool, _ state: PreviewState?, _ example: String?) {
        if preview {
            today = Day.monday(20650)+2
            face = example == "First chore" ? .setup : state == .loading ? .loading : state == .failed ? .failed : state == .empty ? .setup : .board
            rota = face == .board || example == "First chore" ? Self.sample(today,example) : Rota()
        } else {
            today = model.today
            rota = model.rota
            face = model.ready ? (rota.needsSetup ? .setup:.board) : model.error ? .failed:.loading
        }
    }
    static func sample(_ now: Int,_ example: String?) -> Rota {
        var r = Rota()
        let monday = now-2
        for p in ["Mia","Theo","Sam"] { r.name = p; r.addPerson(monday-21) }
        if example == "First chore" { return r }
        r.every = "7"
        for (i,t) in ["Laundry","Recycling","Dishes","Water plants","Sweep floors","Clean kitchen","Take out bins"].enumerated() {
            r.title = t
            r.addChore(monday-21+i)
            let id = r.chores.last!.id
            for j in 0..<4 {
                let d = monday-21+i+j*7
                if d < now { r.tick(id,day:d,today:d) }
            }
        }
        r.me = r.chores[2].owner(now)
        if example == "All done" { r.tick(r.chores[2].id,day:now,today:now) }
        if example == "Day off" { r.me = r.people[0].id }
        if example == "Busy day" {
            for task in ["Cook dinner","Dust the shelves","Wash the windows","Feed the cat","Fold towels","Mop the hallway","Change sheets"] {
                r.title = task
                r.every = "1"
                r.addChore(now)
            }
        }
        if example == "People" {
            for name in ["Lily","Kai","Robin","Alex","Ash"] {
                r.name = name
                r.addPerson(now)
            }
        }
        if example == "Long names" {
            r.title = "Scrub the kitchen tiles and counters"
            r.name = "Alexandria-Marie"
            r.addPerson(now)
            r.addChore(now)
            r.me = r.chores.last?.owner(now)
        }
        return r
    }
}

private struct RotaTile: View {
    let c: TileContext
    @ObservedObject var model = Kitchen.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let snap = Snapshot(model,c.isPreview,c.previewState,c.previewExample)
        let mine = snap.rota.mine(snap.today)
        let todo = mine.filter { $0.ticks[snap.today] == nil }
        let title = todo.first?.title ?? (mine.isEmpty ? "Day off":"Done")
        let count = todo.count
        let normal = snap.face == .board
        let label = normal ? (count > 0 ? "My turn":"Today") : "Chore Rota"
        let value = normal ? (count > 1 ? "\(count) left":title) : snap.face == .setup ? "Set up":snap.face == .loading ? "Loading":"Retry"
        let art: Sketch = normal ? (count == 0 ? .check : count > 1 ? .list : .forChore(title)) : snap.face == .loading ? .wait:.house
        let w = c.size.width, h = c.size.height
        let radius = min(w,h) * 0.21
        let rim: CGFloat = min(3.3,max(1.3,h*0.052))
        let inset: CGFloat = max(4,rim+2)
        let big = min(26,max(17,h*0.302))
        let small = min(14,max(10.5,h*0.205))
        let icon = min(h*0.58,w*0.30)
        ZStack {
            Slate(rim:rim,radius:radius)
            Group {
                if c.tier == .glyph {
                    if normal && count > 0 {
                        Text("\(count)").font(.chalk(min(18,h*0.55))).minimumScaleFactor(0.76)
                    } else { Doodle(kind:art,size:min(w,h)-inset*2) }
                } else {
                    ViewThatFits {
                        if w >= 90 && h >= 47 {
                            HStack(spacing:4) {
                                Doodle(kind:art,size:icon)
                                lettering(value,label,big,small)
                            }.fixedSize()
                        }
                        if !normal && h >= 54 {
                            VStack(spacing:1) {
                                Doodle(kind:art,size:min(h*0.38,32))
                                Text(value).font(.hand(max(17,h*0.26),bold:true))
                            }.fixedSize()
                        }
                        if w >= 66 && h >= 47 {
                            lettering(value,label,big,small).fixedSize()
                        }
                        if normal && count > 0 {
                            if w >= 90 && h >= 47 {
                                HStack(spacing:5) {
                                    Doodle(kind:art,size:icon)
                                    lettering("\(count) left","Today",big,small)
                                }.fixedSize()
                            }
                            VStack(spacing:0) {
                                Text("\(count)").font(.chalk(max(13,h*0.36)))
                                Text("today").font(.hand(11,bold:true)).foregroundStyle(Color.cream)
                            }.fixedSize()
                        }
                        Text(snap.face == .loading ? "Wait" : normal && count == 0 && mine.isEmpty ? "Off" : value)
                            .font(.hand(max(13,min(18,w*0.25)),bold:true)).fixedSize()
                        if normal && count > 0 {
                            Text("\(count) left").font(.hand(13,bold:true)).fixedSize()
                            Text("\(count)").font(.chalk(14)).fixedSize()
                        }
                        Doodle(kind:art,size:min(w,h)-inset*2)
                    }
                }
            }.lineLimit(1).foregroundStyle(Color.butter)
                .rewrite(label + value,enabled: !reduced && !c.isPreview && c.dockVisible)
                .padding(inset)
            RoundedRectangle(cornerRadius:radius,style:.continuous)
                .strokeBorder(c.isPopupOpen ? Color.sea : Color.butter.opacity(c.isHovered ? 0.92:0),lineWidth:c.isPopupOpen ? 2.4:1.6)
            if c.isPressed { RoundedRectangle(cornerRadius:radius,style:.continuous).fill(Color.black.opacity(0.22)) }
        }.frame(width:w,height:h)
            .scaleEffect(c.isPressed ? 0.94:1)
            .tileValue("\(label), \(value)")
    }
    func lettering(_ value: String,_ label: String,_ big: CGFloat,_ small: CGFloat) -> some View {
        VStack(spacing:0) {
            Text(label).font(.hand(small,bold:true)).foregroundStyle(Color.cream)
            Text(value).font(.chalk(big))
        }
    }
}
