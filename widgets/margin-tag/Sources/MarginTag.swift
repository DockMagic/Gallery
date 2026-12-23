import DockMagicKit
import SwiftUI

let ink = Color(red:0.09,green:0.21,blue:0.19)
let paper = Color(red:1,green:0.95,blue:0.83)
let rust = Color(red:0.69,green:0.08,blue:0.06)
let brass = Color(red:0.84,green:0.55,blue:0.22)
let mint = Color(red:0.63,green:0.91,blue:0.77)
struct MarginTag: DockWidget {
    let id = "margin-tag"
    let name = "Margin Tag"
    let symbol = "tag.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:464,height:624)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Loss"] }
    func tile(_ c:TileContext) -> some View {
        Face(c:c, demo:sample(c.isPreview,c.previewState,c.previewExample))
    }
    func popup(_ c:PopupContext) -> some View {
        Editor(demo:sample(c.isPreview,c.previewState,c.previewExample))
    }
    func sample(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Book? {
        guard preview else { return nil }
        var b = Book()
        if state == .loading { b.version = -1 }
        if state == .failed { b.version = -2 }
        guard state != .empty, b.version == 1 else { return b }
        for (n,p) in [("Linen pouch","28"),("Bud vase","35"),("Clay earrings",example == "Loss" ? "13" : "24")] {
            b.draft = Tag(name:n,fields:["Cost":"12","Price":p,"Market":"8","Fixed":"0.30","Tax":"5"])
            b.save()
        }
        if let tag = b.tags.first { b.draft = tag }
        return b
    }
}
func shortPrice(_ x:Double,_ width:CGFloat)->String {
    if x < 1 || CGFloat(money(x).count)*6.7 <= width { return money(x) }
    if x<999.5 { return "$"+String(Int(x.rounded())) }
    let divisor:Double = x>=999500 ? 1000000 : 1000
    return "$"+String(Int((x/divisor).rounded()))+(divisor==1000 ? "K":"M")
}
struct Face:View {
    let c:TileContext
    let demo:Book?
    @ObservedObject var model = Ledger.shared
    var body:some View {
        let b = demo ?? model.book
        let q = try? b.tags.first?.solve()
        let failed = demo == nil ? !model.failure.isEmpty : b.version == -2
        let waiting = demo == nil ? !model.ready : b.version == -1
        let w = c.size.width, h = c.size.height
        let full = c.tier == .full
        let side = c.edge != .bottom
        let tiny = side && h<30
        let gap:CGFloat = side ? min(8,h*0.115):min(14,h*0.23)
        let depth:CGFloat = side ? min(h*0.22,17):min(w*0.17,h*0.41)
        let stub:CGFloat = min(10,h*0.09)
        let r = min(10,h*(side ? 0.086:0.15))
        let hole = depth*0.58
        let pivot = CGPoint(x:side ? w/2:gap+hole,y:side ? gap+hole:h/2)
        let space = w-(side ? 4:gap+depth+stub+4)
        let loss = (q?.profit ?? 0)<0
        let status = failed ? (tiny ? "Fix":"Retry") : waiting ? (tiny ? "Wait":"Loading") : (tiny ? "New":"New tag")
        let angle:Double = c.isPressed ? 0 : c.isPopupOpen ? -1.8 : c.isHovered ? 1.3:0
        ZStack(alignment:.topLeading) {
            VStack(spacing:side && loss && !full ? -2:0) {
                if let q, !failed {
                    let amount = -q.profit
                    let lossText = amount<1 && side && !full ? String(Int((amount*100).rounded()))+"¢":shortPrice(amount,space*0.85)
                    if full && !side && !loss {
                        Text("MARGIN TAG").tracking(1.2).font(.system(size:min(15,h*0.19),weight:.bold))
                    }
                    Text(shortPrice(q.price,space))
                        .font(.system(size:min(38,h*(side ? (loss ? 0.33:0.42):0.42)),weight:.bold,design:.serif))
                        .minimumScaleFactor(0.55)
                    if loss {
                        Text((side && !full ? "−":"Loss ")+lossText)
                            .font(.system(size:min(18,max(10,h*0.21)),weight:.bold))
                            .minimumScaleFactor(0.68)
                    }
                    if full && (!loss || h>=52) {
                        Text(percent(q.margin) + (percent(q.margin).count > 6 && side ? "" : " margin"))
                            .font(.system(size:min(16,max(10,h*(loss ? 0.16:0.18))),weight:.semibold)).minimumScaleFactor(0.76)
                    }
                } else {
                    Text(status).font(.system(size:min(full ? 16:12,h*0.45),weight:.semibold,design:.serif)).minimumScaleFactor(0.8)
                    if full { Text("Margin Tag").font(.system(size:11)) }
                }
            }
            .lineLimit(1).foregroundStyle(loss || failed ? rust:ink)
            .frame(width:space,height:side ? h-gap-depth-stub-2:h-6)
            .padding(.leading,side ? 2:depth+2).padding(.top,side ? depth:2)
            .frame(width:side ? w:w-gap-1,height:side ? h-gap-1:h-2,alignment:.topLeading)
            .background(Fiber(depth:depth,across:!side,stub:stub)
            .shadow(color:.black.opacity(c.isHovered ? 0.65:0.4),radius:c.isHovered ? 3:1.3,y:1))
            .offset(x:side ? 0:gap,y:side ? gap:1)
            .modifier(Hanging(pivot:pivot,figures:q?.figures ?? [],amplitude:side ? 4:1.8,tilt:angle))
            Twine(radius:r,reach:(gap+hole)-0.6,across:!side).position(pivot)
        }
        .frame(width:w,height:h,alignment:.topLeading)
        .scaleEffect(c.isPressed ? 0.91:1)
        .tileValue(failed ? "Storage error" : q.map { money($0.price)+", "+percent($0.margin)+" margin"+(loss ? ", loss "+money(-$0.profit):"") } ?? status)
    }
}
struct Editor:View {
    let demo:Book?
    @ObservedObject var model = Ledger.shared
    @State private var ceiling:Double?
    @State private var deleting = false
    var book:Book { demo ?? model.book }
    var tag:Tag { book.draft }
    var q:Quote? { try? tag.solve() }
    var updating:Bool { book.tags.contains { $0.id == tag.id } }
    func change(_ body:(inout Book)->Void) {
        deleting = false
        if demo == nil { model.change(body) }
    }
    func binding(_ k:String)->Binding<String> {
        Binding(get:{ k=="Name" ? tag.name : tag.fields[k] ?? "" }, set:{ value in
            change {
                if k=="Name" { $0.draft.name = value }
                else { $0.draft.fields[k] = value.isEmpty ? nil:value }
            }
        })
    }
    func field(_ key:String,_ label:String)->some View {
        let main = inputs.contains(key)
        let calculated = main && tag.keys.count>=2 && !tag.keys.contains(key)
        return VStack(alignment:.leading,spacing:3) {
            Text(label).font(.system(size:12,weight:.semibold))
            HStack(spacing:1) {
                if calculated {
                    Text(q?.display(key) ?? "—").minimumScaleFactor(0.6).foregroundStyle(ink)
                    Spacer(minLength:0)
                } else {
                    TextField(main ? "Enter":"0",text:binding(key)).textFieldStyle(.plain)
                        .accessibilityLabel(label)
                    if main && tag.keys.contains(key) {
                        Button { binding(key).wrappedValue = "" } label:{
                            Image(systemName:"xmark.circle.fill").font(.system(size:13)).frame(width:20,height:24)
                        }.help("Clear "+key)
                    }
                }
            }.font(.system(size:main ? 17:14,weight:.medium)).monospacedDigit()
                .padding(.horizontal,7).frame(height:main ? 34:28)
                .background(calculated ? mint.opacity(0.64):Color.white.opacity(0.8),in:RoundedRectangle(cornerRadius:6))
        }.frame(maxWidth:.infinity)
    }
    var hint:String {
        do {
            let r = try tag.solve()
            if tag.keys.contains("Margin") || tag.keys.contains("Markup") {
                return "At cent precision · \(percent(r.margin)) margin · \(percent(r.markup)) markup"
            }
            return "Clear an input to change the pair."
        } catch { return error.localizedDescription }
    }
    func total(_ label:String,_ value:Double?,_ strong:Bool=false)->some View {
        VStack(alignment:.leading,spacing:2) {
            Text(label).font(.system(size:12,weight:.semibold))
            Text(value.map(money) ?? "—").font(.system(size:strong ? 23:17,weight:.bold,design:.serif)).minimumScaleFactor(0.52)
        }.frame(maxWidth:.infinity,alignment:.leading)
            .foregroundStyle(strong && (value ?? 0)<0 ? rust:ink)
    }
    var sheet:some View {
        VStack(spacing:8) {
            Color.clear.frame(height:26)
            HStack {
                TextField("Product name",text:binding("Name")).textFieldStyle(.plain).font(.system(size:21,weight:.bold,design:.serif))
                Button("New tag") { change { $0.open(Tag()) } }
                if book.previous != nil {
                    Button("Go back") { change { if let old = $0.previous { $0.draft = old; $0.previous = nil } } }
                }
            }
            Text(hint).font(.system(size:12)).minimumScaleFactor(0.8).frame(maxWidth:.infinity,alignment:.leading)
            HStack(spacing:7) {
                field("Cost","Cost $")
                field("Price","Price $")
            }
            HStack(spacing:7) {
                field("Margin","Margin %")
                field("Markup","Markup %")
            }
            HStack {
                Text("Adjust price").fontWeight(.medium)
                let high = ceiling ?? min(999999999,max(1,(q?.price ?? 1)*2,(q?.cost ?? 1)*2))
                Slider(value:Binding(get:{ min(high,q?.price ?? 0.01) },set:{ x in
                    if let q { ceiling = high; change { $0.draft.slide(x,cost:q.cost) } }
                }),in:0.01...high,onEditingChanged:{ active in ceiling = active ? high:nil })
                    .disabled(q == nil).tint(ink).accessibilityLabel("Adjust price")
            }
            Tear().stroke(ink.opacity(0.48),style:StrokeStyle(lineWidth:1,dash:[5,4])).frame(height:1)
            HStack {
                field("Market","Marketplace %")
                field("Fixed","Fee per sale $")
                field("Tax","Tax on top %")
            }
            if let result = q, result.profit < 0 {
                Text("LOSES "+money(-result.profit)+" per sale").tracking(0.7).bold()
                    .foregroundStyle(paper).frame(maxWidth:.infinity).frame(height:23).background(rust)
            } else {
                Text("Margin uses price  ·  Markup uses cost").font(.system(size:12,weight:.semibold)).frame(maxWidth:.infinity).frame(height:23).background(ink.opacity(0.06))
            }
            HStack(alignment:.firstTextBaseline) {
                total("Buyer pays",q.map{$0.price+$0.tax})
                total("Fees",q?.fees)
                total((q?.profit ?? 0)<0 ? "Loss after costs":"You keep",q?.profit,true)
            }
            HStack {
                if updating {
                    Button(deleting ? "Confirm removal":"Remove") {
                        if deleting { change { b in b.tags.removeAll { $0.id == tag.id }; b.draft = Tag() } }
                        else { deleting = true }
                    }.foregroundStyle(rust)
                    if deleting { Button("Cancel"){ deleting = false } }
                } else { Text("Tax is passed on.").font(.system(size:12)) }
                Spacer()
                Button { change { $0.save() } } label:{
                    Text(updating ? "Update tag":"Save tag").bold().padding(.horizontal,20).frame(height:32).background(ink,in:Capsule()).foregroundStyle(paper)
                }.disabled(q == nil).opacity(q == nil ? 0.48:1)
            }
        }.padding(.horizontal,20).padding(.bottom,16)
            .foregroundStyle(ink).background(Fiber(depth:31)
            .shadow(color:.black.opacity(0.3),radius:4,y:3))
            .modifier(Hanging(pivot:CGPoint(x:218,y:16),figures:q?.figures ?? [],amplitude:1.25))
            .overlay(alignment:.top) { Twine(radius:9,reach:34).offset(y:7) }
            .environment(\.colorScheme,.light)
    }
    var string:some View {
        ZStack {
            Rectangle().fill(brass).frame(height:2).offset(y:-39)
            if book.tags.isEmpty {
                Text("Saved products will hang here.").padding(.horizontal,12).background(ink)
            } else {
                ScrollView(.horizontal,showsIndicators:false) {
                    LazyHStack(spacing:12) {
                        ForEach(book.tags) { t in
                            Button { change { $0.open(t) } } label:{
                                VStack(spacing:2) {
                                    Color.clear.frame(height:14)
                                    Text(t.name).fontWeight(.semibold).truncationMode(.tail)
                                    if let r = try? t.solve() {
                                        Text(money(r.price)).bold().foregroundStyle(r.profit<0 ? rust:ink).minimumScaleFactor(0.65)
                                    }
                                }.padding(.horizontal,6).frame(width:112,height:60).foregroundStyle(ink)
                                    .background(Fiber(depth:15,stub:4)
                                    .shadow(color:.black.opacity(0.35),radius:2,y:2))
                                    .rotationEffect(.degrees((t.id.uuid.0.isMultiple(of:2) ? 1.0 : -1.0) * (2.0 + Double(t.id.uuid.1 % 5)*0.5)),anchor:UnitPoint(x:0.5,y:0.15))
                                    .overlay(alignment:.top) { Twine(radius:5,reach:27).offset(y:4) }
                                    .padding(.top,18)
                                    .overlay(alignment:.bottom) { if tag.id == t.id { Capsule().fill(mint).frame(width:35,height:3).offset(y:7) } }
                            }.help(t.name)
                        }
                    }.padding(.horizontal,16)
                }
            }
        }.frame(height:94)
    }
    var body:some View {
        let ready = demo.map{$0.version==1} ?? model.ready
        let failure = demo.map{$0.version == -2 ? "Couldn’t read your tags. Stored data is untouched.":""} ?? model.failure
        VStack(spacing:8) {
            HStack {
                Text("Margin Tag").font(.system(size:21,weight:.bold,design:.serif))
                Spacer()
                if ready { Text("\(book.tags.count) saved").foregroundStyle(mint) }
            }.padding(.horizontal,18)
            if !failure.isEmpty {
                HStack {
                    Text(failure)
                    Button("Retry") { if ready { change { _ in } } else { Task { await model.load() } } }.bold()
                }.foregroundStyle(paper)
            }
            if ready {
                sheet.padding(.horizontal,14).padding(.top,10)
                string
            } else {
                Image(systemName:"tag").font(.title)
                if failure.isEmpty { Text("Reading saved tags") }
            }
        }.lineLimit(1).buttonStyle(.plain).font(.system(size:13)).foregroundStyle(paper)
            .frame(maxWidth:.infinity,maxHeight:.infinity).background(ink)
    }
}
