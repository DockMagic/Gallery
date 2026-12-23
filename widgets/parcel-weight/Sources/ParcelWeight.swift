import DockMagicKit
import SwiftUI

struct ParcelWeight: DockWidget {
    let id = "parcel-weight"
    let name = "Parcel Weight"
    let symbol = "scalemass"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:448,height:532)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { WeightTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Counter(c:c) }
}

extension Ledger {
    static func example(_ state:PreviewState?) -> Ledger {
        if state == .empty || state == .loading || state == .failed { return Ledger() }
        var b = Ledger()
        b.put(Parcel(name:"express",version:"5.3.0",bytes:76638,files:10,dependencies:28,licence:"MIT",note:nil))
        b.put(Parcel(name:"picocolors",version:"1.1.1",bytes:6371,files:7,dependencies:0,licence:"ISC",note:nil))
        return b
    }
}

struct WeightTile:View {
    let c:TileContext
    @ObservedObject var model = PostOffice.shared
    var body:some View {
        let b = c.isPreview ? Ledger.example(c.previewState) : model.book
        let busy = c.isPreview ? c.previewState == .loading : model.busy
        let failed = c.isPreview ? c.previewState == .failed : !model.error.isEmpty || !model.storageError.isEmpty
        let h = c.size.height, w = c.size.width
        let side = c.edge != .bottom
        let full = c.tier == .full
        let tiny = c.tier == .glyph
        let status = busy ? "Weighing" : failed ? "Retry" : "Weigh"
        let value = b.last?.size ?? status
        let label = b.last?.name ?? (busy || failed ? "Parcel Weight" : "Try express")
        let font:CGFloat = b.last == nil ? min(14,max(10,h*0.24)) : min(34,max(13,h*0.32))
        let words = VStack(spacing:0) {
            if full || (!side && !tiny) {
                Text(label).font(.system(size:min(16,max(10,h*0.19)),weight:.medium)).truncationMode(.middle)
            }
            if side && tiny {
                Text(busy && b.last == nil ? "Busy" : value.replacingOccurrences(of:" ",with:""))
                    .font(.system(size:10,weight:.semibold)).fontWidth(.compressed).minimumScaleFactor(0.93)
            } else {
            Text(value).font(.system(size:font,weight:.bold,design:.rounded)).monospacedDigit()
                .fontWidth(side ? .condensed : .standard).minimumScaleFactor(0.72)
            }
        }.foregroundStyle(paper).lineLimit(1)
        let scale = Balance(book:b).overlay(alignment:.topTrailing) {
            if b.last != nil && (busy || failed) {
                Image(systemName:busy ? "hourglass" : "exclamationmark.circle.fill").font(.system(size:10)).foregroundStyle(brass)
            }
        }
        Group {
            if side {
                VStack(spacing:0) { scale; words.fixedSize(horizontal:false,vertical:true) }
                    .padding(.vertical,h > 40 ? 3 : 1).padding(.horizontal,2)
            } else {
                HStack(spacing:3) {
                    scale.frame(width:w * (tiny ? 0.39 : 0.48))
                    words.frame(maxWidth:.infinity)
                }.padding(.horizontal,4).padding(.vertical,2)
            }
        }
        .frame(width:w,height:h)
        .background(enamel)
        .overlay(Color.white.opacity(c.isHovered ? 0.12 : 0))
        .clipShape(RoundedRectangle(cornerRadius:h*0.19))
        .overlay(RoundedRectangle(cornerRadius:h*0.19).strokeBorder(brass.opacity(c.isPopupOpen ? 1 : 0.38),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.93 : 1)
        .tileValue(label + ", " + value)
        .task { if !c.isPreview { await model.load() } }
    }
}

struct Counter:View {
    let c:PopupContext
    @ObservedObject var model = PostOffice.shared
    @FocusState var focused:Bool
    var b:Ledger { c.isPreview ? .example(c.previewState) : model.book }
    var busy:Bool { c.isPreview ? c.previewState == .loading : model.busy }
    var failure:String { c.isPreview ? (c.previewState == .failed ? "Offline. Reconnect and weigh again." : "") : model.error }
    var message:String {
        if busy { return "Checking the latest release…" }
        if !failure.isEmpty { return failure }
        if let a = b.left, let d = b.right {
            guard let x = a.bytes, let y = d.bytes, x >= 0, y >= 0 else { return "Size unavailable for comparison" }
            return x == y ? "Equal unpacked size" : (x > y ? "Left" : "Right") + " is heavier by " + Parcel.size(max(x,y)-min(x,y))
        }
        return b.last == nil ? "Enter a package name to begin" : "Weigh another package to compare"
    }
    var body:some View {
        VStack(spacing:10) {
            HStack {
                Text("Parcel Weight").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Text("UNPACKED SIZE").tracking(1.5).font(.system(size:11,weight:.bold)).foregroundStyle(brass)
            }
            HStack(spacing:8) {
                TextField("",text:$model.book.draft)
                    .overlay(alignment:.leading) { if model.book.draft.isEmpty { Text("Package name").foregroundStyle(ink.opacity(0.75)).allowsHitTesting(false) } }
                    .textFieldStyle(.plain).focused($focused).onSubmit { model.weigh() }
                    .foregroundStyle(ink).padding(.horizontal,12).frame(height:36).background(paper,in:RoundedRectangle(cornerRadius:8))
                    .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(brass,lineWidth:focused ? 2 : 0))
                Button { model.weigh() } label: {
                    Text(b.targetRight ? "Weigh right" : "Weigh left").bold().frame(width:108,height:36)
                        .foregroundStyle(ink).background(brass.gradient,in:RoundedRectangle(cornerRadius:8))
                }
            }
            Text("Package only, excluding dependencies  ·  1 kB = 1,000 bytes").font(.system(size:12))
            Balance(book:b).frame(height:131)
            Text(message).font(.system(size:13,weight:.semibold)).foregroundStyle(brass)
            HStack(spacing:12) { ticket(false,b.left); ticket(true,b.right) }.frame(height:164)
            HStack {
                Text("Recent").bold()
                if !model.storageError.isEmpty { Text(model.storageError).font(.caption) }
                else if b.recent.isEmpty { Text("Your last six packages will appear here.").font(.caption) }
                else {
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack {
                            ForEach(Array(b.recent.enumerated()),id:\.offset) { _,p in
                                Button { model.error = ""; model.book.put(p) } label: {
                                    Text(verbatim:p.name).lineLimit(1).padding(.horizontal,10).frame(height:29)
                                        .background(green,in:Capsule())
                                }.help("Use saved release on the selected pan")
                            }
                        }
                    }
                }
            }.frame(height:32)
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
        .buttonStyle(.plain).foregroundStyle(paper).background(enamel)
        .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(brass.opacity(0.5)).padding(5).allowsHitTesting(false))
        .disabled(!c.isPreview && (busy || !model.ready))
        .task { if !c.isPreview { await model.load(); focused = true } }
    }
    func ticket(_ right:Bool,_ item:Parcel?) -> some View {
        let selected = b.targetRight == right
        return VStack(spacing:5) {
            Button {
                model.book.targetRight = right
                focused = true
            } label: {
                HStack {
                    Image(systemName:selected ? "largecircle.fill.circle" : "circle")
                    Text(right ? "Right pan" : "Left pan").bold()
                    Spacer()
                    if selected { Text("NEXT").font(.system(size:10,weight:.heavy)) }
                }.padding(.horizontal,10).frame(height:28).background(selected ? brass : paper.opacity(0.2))
                    .foregroundStyle(selected ? ink : paper)
            }
            if let p = item {
                ScrollView {
                    VStack(alignment:.leading,spacing:3) {
                        Text(verbatim:p.name+" · "+p.version).bold().textSelection(.enabled)
                        Text(p.size).font(.system(size:21,weight:.bold,design:.rounded)).monospacedDigit()
                        Text((p.files.map(String.init) ?? "Unknown") + (p.files == 1 ? " file" : " files"))
                        Text("\(p.dependencies) direct " + (p.dependencies == 1 ? "dependency" : "dependencies"))
                        Text(verbatim:"Licence · "+p.licence)
                        if let note = p.note { Text(verbatim:"Deprecated · "+note).bold().foregroundStyle(Color(red:0.63,green:0.14,blue:0.07)) }
                        if let date = p.date { Text(date.formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day().year().hour().minute())).font(.system(size:11)) }
                    }.font(.system(size:12)).frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,10).padding(.vertical,5)
                }.foregroundStyle(ink).background(paper)
            } else {
                Spacer()
                Text(right ? "Compare a package" : "First package").font(.system(size:13,weight:.medium))
                let example = right ? "picocolors" : "express"
                Button("Try "+example) {
                    model.book.targetRight = right
                    model.book.draft = example
                    model.weigh()
                }.padding(.horizontal,12).frame(height:29).foregroundStyle(ink).background(paper,in:Capsule())
                Spacer()
            }
        }.frame(maxWidth:.infinity).background(ink.opacity(0.45))
            .clipShape(RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(selected ? brass : paper.opacity(0.38),lineWidth:selected ? 2 : 1).allowsHitTesting(false))
    }
}
