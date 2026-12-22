import DockMagicKit
import SwiftUI

struct RulerConvert: DockWidget {
    let id = "ruler-convert"
    let name = "Ruler Convert"
    let symbol = "ruler"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewExamples: [String] { ["Print sizes"] }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:456,height:428)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { RulerConvertTile(c:c) }
    func popup(_ c: PopupContext) -> some View { RulerConvertPopup(c:c) }
}

struct RulerConvertTile: View {
    let c: TileContext
    @ObservedObject var model = Instrument.shared
    var body: some View {
        let r = c.isPreview ? (c.previewExample == "Print sizes" ? Reading(pair:Pair(.printSize),raw:"2480") : Reading()) : model.book.pinned
        let w = c.size.width
        let h = c.size.height
        let large = h >= 52
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let value = r.result ?? 0
        let number = (1...(w > 100 ? 6 : 4)).reversed().map { digits(value,$0) }.first {
            CGFloat($0.count) * (large ? 10 : 7.2) <= w-9
        } ?? digits(value,1)
        let unit = r.pair.to
        let fits = CGFloat(number.count) * (large ? 12 : 9) + CGFloat(unit.count)*8 + 5 < w-10
        ZStack {
            Steel()
            if large || fits {
                Canvas { ctx,s in
                    let mid = s.width/2
                    for i in -40...40 {
                        let x = mid + CGFloat(i)*4
                        guard x > 4 && x < s.width-4 else { continue }
                        let length: CGFloat = (i%5 == 0 ? 9 : 5) * (h >= 62 ? 1 : 0.62)
                        ctx.fill(Path(CGRect(x:x-0.5,y:0,width:1,height:length)),with:.color(ink))
                        if large { ctx.fill(Path(CGRect(x:x-0.5,y:s.height-length,width:1,height:length)),with:.color(ink)) }
                    }
                    ctx.fill(Path(CGRect(x:mid-1.5,y:0,width:3,height:h >= 62 ? 11 : 7)),with:.color(signal))
                }
            }
            if failed || loading {
                Text(failed ? "Retry" : "Loading").font(.system(size:large ? 16 : 12,weight:.bold)).fontWidth(.condensed)
            } else {
                VStack(spacing:0) {
                    if large && fits && w > CGFloat((digits(parseValue(r.raw) ?? 0,4)+r.pair.from).count)*7+14 {
                        Text(digits(parseValue(r.raw) ?? 0,4)+" "+r.pair.from)
                            .font(.system(size:12,weight:.semibold)).minimumScaleFactor(0.85)
                    }
                    if fits {
                        HStack(alignment:.firstTextBaseline,spacing:3) {
                            Text(number).font(.system(size:large ? min(29,max(17,h*0.31)) : 14,weight:.bold))
                            Text(unit).font(.system(size:large ? 13 : 11,weight:.semibold))
                        }.minimumScaleFactor(0.84)
                    } else {
                        Text(number).font(.system(size:large ? 18 : 13,weight:.bold)).fontWidth(number.count > 5 ? .compressed : .standard).minimumScaleFactor(0.8)
                        Text(unit).font(.system(size:10,weight:.semibold)).fontWidth(.condensed)
                    }
                }.monospacedDigit().padding(.top,!large && fits ? 4 : 0).padding(.horizontal,4)
            }
        }
        .foregroundStyle(ink).lineLimit(1)
        .overlay(c.isPressed ? ink.opacity(0.28) : c.isHovered ? .white.opacity(0.19) : .clear)
        .clipShape(RoundedRectangle(cornerRadius:8))
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(c.isPopupOpen ? signal : .white.opacity(0.65),lineWidth:c.isPopupOpen ? 2 : 1))
        .frame(width:max(1,w-4),height:max(1,h-4)).scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue(failed ? "Retry" : loading ? "Loading" : r.raw+" "+r.pair.from+" equals "+digits(r.result ?? 0)+" "+unit)
    }
}

struct RulerConvertPopup: View {
    let c: PopupContext
    @ObservedObject var model = Instrument.shared
    @State private var copied: Reading?
    @FocusState private var typing: Bool
    var book: Book {
        if !c.isPreview { return model.book }
        var sample = Book()
        if c.previewState != .empty {
            sample.favorites = [Pair(.temperature),Pair(.weight),Pair(.web)]
            sample.current.raw = "10"
        }
        if c.previewExample == "Print sizes" { sample.current = Reading(pair:Pair(.printSize),raw:"2480") }
        return sample
    }
    var p: Pair { book.current.pair }
    var body: some View {
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        VStack(spacing:12) {
            HStack {
                Image(systemName:"ruler").foregroundStyle(.orange)
                Text("Ruler Convert").font(.system(size:18,weight:.semibold))
                Spacer()
                Menu(p.kind.rawValue) {
                    ForEach(Kind.allCases,id:\.self) { kind in
                        Button(kind.rawValue) { model.book.current.pair = Pair(kind) }
                    }
                }.frame(width:148)
            }.frame(height:26)
            if loading || (failed && c.isPreview) {
                Spacer()
                Image(systemName:"ruler").font(.largeTitle)
                Text(failed ? "Couldn’t load saved conversions" : "Loading saved conversions")
                if failed { Button("Retry") { Task { await model.load() } } }
                Spacer()
            } else {
                controls
            }
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(LinearGradient(colors:[Color(red:0.15,green:0.19,blue:0.23),ink],startPoint:.top,endPoint:.bottom))
        .foregroundStyle(.white).environment(\.colorScheme,.dark)
        .onChange(of:book.current) { _,_ in copied = nil }
    }

    @ViewBuilder var controls: some View {
        let r = book.current
        let output = r.result.map { digits($0) }
        let pinned = book.pinned == r
        let saved = book.favorites.contains(p)
        HStack(spacing:10) {
            units(true)
            TextField("Enter a value",text:c.isPreview ? .constant(r.raw) : $model.book.current.raw)
                .textFieldStyle(.plain).focused($typing)
                .font(.system(size:23,weight:.medium)).monospacedDigit()
                .padding(.horizontal,10).frame(height:38)
                .background(.black.opacity(0.22),in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(.white.opacity(typing ? 0.65 : 0.17)))
            Button { model.book.reverse() } label: { Label("Swap",systemImage:"arrow.up.arrow.down").frame(width:72,height:28) }
                .disabled(output.flatMap(parseValue) == nil)
        }
        Scales(model:model,reading:r)
        HStack(spacing:10) {
            units(false)
            Text(output ?? "Enter a valid number").lineLimit(1).minimumScaleFactor(0.48)
                .font(.system(size:output == nil ? 16 : 26,weight:.bold)).monospacedDigit()
                .frame(maxWidth:.infinity,alignment:.leading).padding(.leading,8)
            Button {
                if let output { Task { do { try await DM.copy(output); copied = r } catch { copied = nil } } }
            } label: {
                Label(copied == r ? "Copied" : "Copy",systemImage:copied == r ? "checkmark" : "doc.on.doc").frame(width:72,height:28)
            }.buttonStyle(.plain).padding(.horizontal,8).background(Color(red:0.76,green:0.12,blue:0.15),in:RoundedRectangle(cornerRadius:6)).disabled(output == nil)
        }.frame(height:38)
        HStack {
            if model.failed && !c.isPreview {
                Button("Retry saving") { model.save() }
            } else if p.kind.presets.isEmpty {
                Label("Drag either ruler",systemImage:"arrow.left.and.right").foregroundStyle(.white.opacity(0.75))
            } else {
                Menu(p.config) {
                    ForEach(p.kind.presets,id:\.self) { n in
                        Button(String(n)+(p.kind == .web ? " px root" : " PPI")) { model.book.current.pair.setting = n }
                    }
                }.frame(width:120)
            }
            Spacer()
            Button { model.book.star() } label: {
                Label(saved ? "Saved" : "Save pair",systemImage:saved ? "star.fill" : "star")
            }.help(saved ? "Remove from favourites" : "Add to favourites")
            Button { model.book.pinned = r } label: {
                Label(pinned ? "Pinned" : "Pin to Dock",systemImage:pinned ? "pin.fill" : "pin")
            }.disabled(output == nil || pinned)
        }.frame(height:26)
        Divider()
        HStack {
            Text("Favourites").fontWeight(.semibold)
            Spacer()
            Button { model.book.current = book.pinned } label: {
                Label("Recall pin",systemImage:"pin")
            }.buttonStyle(.plain)
        }.font(.system(size:12)).frame(height:20)
        if book.favorites.isEmpty {
            Text("Save a pair to keep it here for quick access.").foregroundStyle(.white.opacity(0.74))
                .frame(maxWidth:.infinity,alignment:.leading).frame(height:28)
        } else {
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {
                    ForEach(book.favorites.indices,id:\.self) { i in
                        let item = book.favorites[i]
                        Button(item.label) { model.book.current.pair = item }
                            .padding(.horizontal,9).frame(height:26).background(.white.opacity(0.12),in:Capsule())
                            .buttonStyle(.plain)
                    }
                }
            }.frame(height:28)
        }
    }
    func units(_ top: Bool) -> some View {
        Menu(top ? p.from : p.to) {
            ForEach(p.units.indices,id:\.self) { i in
                Button(p.units[i].0) {
                    var q = p
                    if i == (top ? p.b : p.a) { q.a = p.b; q.b = p.a }
                    else if top { q.a = i } else { q.b = i }
                    model.book.current.pair = q
                }
            }
        }.frame(width:92)
    }
}
