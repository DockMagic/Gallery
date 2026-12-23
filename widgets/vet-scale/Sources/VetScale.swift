import DockMagicKit
import SwiftUI

struct VetScale: DockWidget {
    let id = "vet-scale"
    let name = "Vet Scale"
    let symbol = "scalemass.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:480,height:596)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Dog","Holding","Edit","Calendar","Target","First reading"] }
    func tile(_ c: TileContext) -> some View { VetScaleTile(c:c) }
    func popup(_ c: PopupContext) -> some View { VetScalePopup(c:c) }
}

struct Face {
    var book: Book
    var status: ScaleStore.Status
    var unsaved: Bool
    var today: Day
    @MainActor init(store:ScaleStore, preview:Bool, state:PreviewState?, example:String?) {
        today = preview ? Day(key:20260824) : store.today
        unsaved = !preview && store.unsaved
        status = store.status
        book = store.book
        if preview {
            status = .ready
            book = Book()
            switch state {
            case .empty: break
            case .loading: status = .loading
            case .failed: status = .failed
            default:
                book = Book.example(today,dog:example=="Dog")
                if example == "Edit" { book.cat.note = Note(day:today,entry:book.cat.latest) }
                if example=="Holding" || example=="Calendar" {
                    book.cat.note = Note(day:today)
                    book.cat.note?.holding = true
                    book.cat.note?.together = "70.25"
                    book.cat.note?.alone = "65.8"
                    book.cat.note?.score = 5
                }
                if example=="Target" { book.cat.rangeNote = RangeNote(book.cat.target) }
                if example=="First reading" {
                    book.cat = Journal(entries:[Reading(day:today,weight:412)])
                }
            }
        }
    }
    var pet: Pet { book.pet }
    var log: Journal { book.current }
    var last: Reading? { log.latest }
    var delta: Int? {
        guard let last, let base = log.baseline(today) else { return nil }
        return last.weight-base.weight
    }
    var empty: String { status == .failed ? "Read error" : status == .loading ? "Loading" : "Add weight" }
    var description: String {
        let info = last.map { Mass.kg($0.weight) } ?? empty
        return "\(pet.rawValue) • " + info + (delta.map { " • \(Mass.kg($0,signed:true)) in 3 months" } ?? "") + (unsaved ? " • Not saved" : "")
    }
}

struct VetScaleTile: View {
    let c: TileContext
    @ObservedObject private var model = ScaleStore.shared
    @State private var hoverPass = 0
    var body: some View {
        let f = Face(store:model,preview:c.isPreview,state:c.previewState,example:c.previewExample)
        let w = c.size.width, h = c.size.height
        let wide = c.edge == .bottom
        let full = c.tier == .full
        let radius = min(w,h)*0.22
        let plate = RoundedRectangle(cornerRadius:radius,style:.continuous)
        let event = DialEvent(pet:f.pet,weight:f.last?.weight,trigger:hoverPass,reading:f.last?.id)
        ZStack {
            plate.fill(enamel)
            plate.fill(Color.white.opacity(c.isPressed ? 0.19 : c.isPopupOpen ? 0.11 : c.isHovered ? 0.075 : 0))
            plate.strokeBorder(c.isPressed ? Color.milk : c.isPopupOpen ? .honey : .mint.opacity(c.isHovered ? 0.95 : 0.36),lineWidth:c.isPopupOpen || c.isPressed ? 2 : 1)
            if wide {
                HStack(spacing:2) {
                    Instrument(event:event,preview:c.isPreview)
                        .frame(width:w*(full ? 0.48 : 0.43),height:h-5)
                    labels(f,full:full,side:false)
                }.padding(.horizontal,4)
            } else {
                VStack(spacing:0) {
                    HStack(spacing:0) {
                        Instrument(event:event,preview:c.isPreview)
                        if separateUnit(f) {
                            Text("kg").font(.system(size:10,weight:.bold).width(.compressed)).foregroundStyle(Color.milk).fixedSize()
                        }
                    }.frame(height:h*(full ? 0.45 : 0.46))
                    labels(f,full:full,side:true)
                }.padding(.horizontal,3)
            }
        }
        .frame(width:w,height:h)
        .tileValue(f.description)
        .onChange(of:c.isHovered) { _, entered in if entered { hoverPass &+= 1 } }
    }
    func separateUnit(_ f:Face) -> Bool {
        c.edge != .bottom && c.tier == .glyph && (f.last.map { Mass.number($0.weight).count > 4 } ?? false)
    }
    @ViewBuilder func labels(_ face:Face,full:Bool,side:Bool) -> some View {
        let h = c.size.height
        let size = max(11,h*(full ? (side ? 0.265 : 0.36) : (side ? 0.36 : 0.43)))
        let sub = max(10,h*(side ? 0.15 : 0.183))
        VStack(alignment:side ? .center : .leading,spacing:0) {
            if !side && (full || h >= 36) {
                Text(face.pet.rawValue + (full ? " weight" : ""))
                    .font(.system(size:sub,weight:.semibold,design:.rounded)).foregroundStyle(Color.muted)
            }
            if face.unsaved {
                Text("Not saved").font(.system(size:sub,weight:.semibold).width(.compressed)).foregroundStyle(Color.honey)
            } else if let last = face.last {
                Text(c.tier == .glyph ? Mass.number(last.weight)+(separateUnit(face) ? "" : "kg") : Mass.kg(last.weight))
                    .font(.system(size:size,weight:.bold,design:c.tier == .glyph || last.weight >= 1000 ? .default : .rounded))
                    .fontWidth(c.tier == .glyph || (!full && last.weight >= 1000) ? .compressed : last.weight >= 1000 ? .condensed : .standard)
                    .foregroundStyle(Color.milk)
                if full {
                    Text(face.delta.map { Mass.kg($0,signed:true) + (side ? " / 3 mo" : " in 3 mo") } ?? "No 3-mo data")
                        .font(.system(size:sub,weight:.semibold))
                        .fontWidth(abs(face.delta ?? 0) >= 100 ? .condensed : .standard)
                        .foregroundStyle(Color.honey)
                }
            } else {
                Text(c.tier == .glyph && side ? (face.status == .ready ? "Weigh" : face.status == .failed ? "Error" : "Wait") : face.empty).font(.system(size:max(10,min(15,size*0.72)),weight:.semibold,design:.rounded))
                    .fontWidth(full ? .standard : .condensed)
                    .foregroundStyle(face.status == .failed ? Color.honey : Color.milk)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.46).allowsTightening(true)
        .frame(maxWidth:.infinity,alignment:side ? .center : .leading)
    }
}
