import DockMagicKit
import SwiftUI

struct DeskFitter: DockWidget {
    let id = "desk-fitter"
    let name = "Desk Fitter"
    let symbol = "chair"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:720,height:636)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { Sheet(tile:c,popup:nil) }
    func popup(_ c: PopupContext) -> some View { Sheet(tile:nil,popup:c) }
}

struct Sheet: View {
    let tile: TileContext?
    let popup: PopupContext?
    @ObservedObject private var book = Notebook.shared
    @State private var confirming = false
    var preview: Bool { tile?.isPreview ?? popup?.isPreview ?? false }
    var phase: PreviewState? { tile?.previewState ?? popup?.previewState }
    var state: SheetState {
        if !preview { return book.state }
        if phase == .failed { return .failed }
        if phase == .loading { return .loading }
        return .ready
    }
    var f: Fit {
        if preview { return phase == .empty || state != .ready ? Fit() : .example }
        return book.fit
    }
    var status: String {
        switch state {
        case .failed: "Retry"
        case .loading: "Loading"
        case .unsaved: "Unsaved"
        case .ready: f.fields.isEmpty ? "Set up" : "Edit"
        }
    }
    var body: some View {
        if let c = tile { face(c) } else { panel }
    }
    func face(_ c:TileContext) -> some View {
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let small = side && h < 52
        let target = state == .ready ? f.target(.desk) : nil
        let value = target.map { "\($0) cm" } ?? status
        let title = target == nil ? "Desk" : (f.estimated(.desk) ? "Desk ≈" : "Desk")
        let border = c.isPressed ? ink : c.isPopupOpen ? orange : c.isHovered ? blue : ink.opacity(0.32)
        let shape = RoundedRectangle(cornerRadius:min(12,h*0.2))
        return Group {
            if side && w < 46 {
                HStack(spacing:0) {
                    Drawing(fit:f).frame(width:w*0.44)
                    if let target {
                        VStack(spacing:-2) {
                            Text((f.estimated(.desk) ? "≈" : "") + String(target)).font(.system(size:12,weight:.bold,design:.rounded))
                            Text("cm").font(.system(size:10,weight:.medium))
                        }
                    } else {
                        Text(state == .failed ? "Retry" : "Desk").font(.system(size:10,weight:.bold))
                    }
                }.padding(.horizontal,1).padding(.vertical,1)
            } else if side && small {
                HStack(spacing:2) {
                    Drawing(fit:f).frame(width:w*0.34)
                    VStack(spacing:0) {
                        Text(title).fixedSize().font(.system(size:10,weight:.semibold))
                        Text(value.replacingOccurrences(of:" cm",with:"cm"))
                            .font(.system(size:max(11,h*0.26),weight:.bold,design:.rounded))
                    }
                }.padding(2)
            } else if side {
                let caption = Text(title).font(.system(size:max(10,h*0.145),weight:.semibold))
                let number = Text(value).font(.system(size:max(13,min(h*0.235,(w-36)*0.31)),weight:.bold,design:.rounded))
                VStack(spacing:1) {
                    Drawing(fit:f,sideFull:true).frame(maxWidth:.infinity)
                    ViewThatFits(in:.horizontal) {
                        HStack(alignment:.firstTextBaseline,spacing:3) { caption; number }.fixedSize()
                        VStack(spacing:0) { caption; number }
                    }.padding(.horizontal,4)
                }.frame(width:w).padding(.vertical,2)
            } else {
                HStack(spacing:2) {
                    Drawing(fit:f).frame(width:w*0.41)
                    VStack(alignment:.leading,spacing:0) {
                        Text(h < 44 ? title : (target == nil ? "Desk Fitter" : f.estimated(.desk) ? "Desk estimate" : "Desk target"))
                            .font(.system(size:max(10,h*0.18),weight:.semibold,design:.monospaced))
                        Text(value).font(.system(size:target == nil ? max(11,h*0.24) : max(12,h*0.4),weight:.bold,design:.rounded))
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.vertical,2).padding(.horizontal,4)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(ink)
        .frame(width:w,height:h)
        .background(GraphPaper(pitch:max(5,h/8)).overlay(border.opacity(c.isPressed ? 0.23 : c.isHovered ? 0.09 : 0)))
        .clipShape(shape).overlay(shape.strokeBorder(border,lineWidth:c.isPopupOpen || c.isHovered ? 2 : 1))
        .tileValue("\(title) \(value)")
    }

    func action(_ label:String,_ run:@escaping () -> Void) -> some View {
        Button(label,action:run).buttonStyle(.plain).font(.system(size:12,weight:.semibold))
            .padding(.horizontal,10).frame(height:27).background(ink,in:RoundedRectangle(cornerRadius:5)).foregroundStyle(paper)
    }
    func field(_ m: Measure) -> some View {
        TextField("—",text:Binding(get:{ f[m] },set:{ raw in
            guard !preview else { return }
            confirming = false
            var next = f
            next[m] = raw.utf8.count > 1024 ? "Too long" : raw
            book.change(next)
        }))
        .textFieldStyle(.plain).font(.system(size:15,weight:.semibold,design:.monospaced))
        .multilineTextAlignment(.center).padding(.horizontal,4).frame(width:74,height:29)
        .background(.white.opacity(0.86),in:RoundedRectangle(cornerRadius:4))
        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(f.bad(m) ? orange : blue.opacity(0.55)))
        .accessibilityLabel(m.rawValue + " in centimeters")
    }
    func bodyRow(_ m:Measure,_ label:String) -> some View {
        HStack {
            VStack(alignment:.leading,spacing:2) {
                Text(label).font(.system(size:14,weight:.medium))
                if f.bad(m) { Text("Use \(m.range.lowerBound)–\(m.range.upperBound) cm").foregroundStyle(orange) }
                else if m != .height, f[m].isEmpty, let estimate = f.length(m) {
                    Text("Estimated \(Int(estimate.rounded())) cm").foregroundStyle(blue)
                }
            }
            Spacer()
            field(m)
        }.frame(height:39)
    }
    func furniture(_ m:Measure,_ label:String) -> some View {
        HStack(spacing:10) {
            Text(label).frame(width:122,alignment:.leading)
            field(m)
            Text(f.target(m).map { (f.estimated(m) ? "≈ " : "") + "\($0) cm" } ?? "—")
                .font(.system(size:15,weight:.bold,design:.monospaced)).frame(width:108)
            Text(f.advice(m).replacingOccurrences(of:" cm",with:"\u{00A0}cm")).lineLimit(2).fixedSize(horizontal:false,vertical:true).foregroundStyle(f.length(m) == nil ? blue : ink)
            Spacer(minLength:0)
        }.font(.system(size:14,weight:.medium)).frame(height:44)
    }
    func legend(_ label:String, current:Bool) -> some View {
        HStack(spacing:6) {
            Path { path in
                path.move(to:CGPoint(x:0,y:4))
                path.addLine(to:CGPoint(x:30,y:4))
            }.stroke(current ? orange : blue, style:StrokeStyle(lineWidth:2,dash:current ? [5,3] : []))
            .frame(width:30,height:8)
            Text(label).font(.system(size:13,weight:.semibold))
        }
    }
    var panel: some View {
        VStack(spacing:0) {
            HStack {
                Text("Desk Fitter").font(.system(size:25,weight:.bold,design:.serif))
                Spacer()
                if !confirming {
                    legend("Target",current:false)
                    legend("Current",current:true).padding(.leading,10)
                    Spacer()
                }
                if state == .unsaved { action("Retry save") { book.save() } }
                else if confirming {
                    action("Cancel") { confirming = false }
                    action("Clear all measurements") { book.change(Fit()); confirming = false }
                } else if state == .ready {
                    if book.undo != nil && !preview {
                        action("Undo deletion") { if let restored = book.undo { book.change(restored); book.undo = nil } }
                    }
                    if !f.fields.isEmpty { action("Clear all") { confirming = true } }
                }
            }.frame(height:36)
            Rectangle().fill(ink).frame(height:2).padding(.vertical,7)
            HStack(spacing:18) {
                VStack(spacing:5) {
                    Drawing(fit:f,detailed:true).padding(6)
                    Text(f.target(.desk).map { (f.estimated(.desk) ? "Desk estimate  " : "Desk target  ") + "\($0) cm" } ?? "Side elevation")
                        .font(.system(size:17,weight:.bold,design:.monospaced))
                }.frame(width:374).padding(.bottom,8)
                .overlay(Rectangle().strokeBorder(blue.opacity(0.45)))
                VStack(alignment:.leading,spacing:2) {
                    Text("YOUR MEASUREMENTS  /  cm").tracking(1).bold().foregroundStyle(blue)
                    bodyRow(.height,"Standing height, barefoot")
                    bodyRow(.knee,"Floor to knee crease in shoes")
                    bodyRow(.elbow,"Seat to relaxed elbow")
                    bodyRow(.eye,"Seat to eye")
                    bodyRow(.arm,"Shoulder to fingertip")
                    Text(f.length(.eye) ?? 999 <= (f.length(.elbow) ?? 0) ? "Eye height must exceed elbow height." : "Enter height or measure knee and elbow.")
                        .foregroundStyle(blue)
                }
            }.frame(height:312)
            Spacer()
            HStack(spacing:10) {
                Text("SETUP  /  cm").frame(width:122,alignment:.leading)
                Text("CURRENT").frame(width:74)
                Text("TARGET").frame(width:108)
                Text("ADJUSTMENT")
                Spacer()
            }.font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(paper)
                .frame(height:26).padding(.horizontal,6).background(ink).padding(.horizontal,-6)
            furniture(.chair,"Chair seat")
            furniture(.desk,"Desk surface")
            furniture(.screen,"Screen top")
            furniture(.distance,"Eye to screen")
            Spacer()
            Text("Heights from floor  ·  ≈ estimated  ·  Knee estimates include 2 cm for shoes.")
                .foregroundStyle(blue)
        }
        .font(.system(size:12)).foregroundStyle(ink).padding(18)
        .background(GraphPaper(pitch:14))
        .overlay {
            if state == .loading || state == .failed {
                VStack(spacing:16) {
                    Text("Desk Fitter").font(.title.bold())
                    Drawing(fit:Fit(),detailed:true).frame(width:374,height:275)
                    Text(state == .failed ? "Couldn’t read your measurements. Nothing was replaced." : "Opening your measurements…")
                    if state == .failed { action("Try again") { book.load() } }
                }.foregroundStyle(ink).frame(maxWidth:.infinity,maxHeight:.infinity).background(GraphPaper(pitch:14))
            }
        }.environment(\.colorScheme,.light)
    }
}
