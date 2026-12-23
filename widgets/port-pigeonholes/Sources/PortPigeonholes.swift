import SwiftUI
import DockMagicKit

struct PortPigeonholes: DockWidget {
    let id = "port-pigeonholes"
    let name = "Port Pigeonholes"
    let symbol = "envelope.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var previewExamples:[String] { ["Add port"] }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:570,height:628)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { PortTile(c:c) }
    func popup(_ c:PopupContext) -> some View { PostOffice(c:c) }
}
private let ink = Color(red:0.18,green:0.1,blue:0.075)
private let paper = Color(red:1,green:0.93,blue:0.78)
private let brass = Color(red:1,green:0.75,blue:0.39)
private let wood = LinearGradient(colors:[Color(red:0.61,green:0.34,blue:0.18),Color(red:0.35,green:0.16,blue:0.095)],startPoint:.topLeading,endPoint:.bottomTrailing)
private struct Letter:View {
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            func triangle(_ a:CGPoint,_ b:CGPoint,_ c:CGPoint,_ color:Color) {
                var p = Path()
                p.move(to:a)
                p.addLine(to:b)
                p.addLine(to:c)
                p.closeSubpath()
                g.fill(p,with:.color(color))
            }
            let center = CGPoint(x:w/2,y:h*0.6)
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(paper))
            triangle(.init(x:0,y:h),.init(x:w,y:h),.init(x:w/2,y:h*0.38),brass.opacity(0.55))
            triangle(.zero,.init(x:w,y:0),.init(x:w/2,y:h*0.7),ink.opacity(0.28))
            triangle(.zero,.init(x:w,y:0),center,.white)
            g.fill(Path(ellipseIn:CGRect(x:w/2-h*0.17,y:center.y-h*0.17,width:h*0.34,height:h*0.34)),with:.color(.red))
        }.aspectRatio(1.55,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:2)).shadow(radius:2,y:1)
    }
}
private let oak = Color(red:0.72,green:0.41,blue:0.21)
private let grain = LinearGradient(colors:[brass,oak,oak,ink],startPoint:.top,endPoint:.bottom)

private struct Hole:View {
    let lit:Bool
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let d = min(w*0.14,h*0.34)
            let t = d*0.6
            func face(_ points:[CGPoint],_ a:Color,_ b:Color) {
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                g.fill(path,with:.linearGradient(Gradient(colors:[a,b]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            }
            let a = CGPoint.zero, b = CGPoint(x:w,y:0)
            let c = CGPoint(x:w,y:h), e = CGPoint(x:0,y:h)
            let i = CGPoint(x:d,y:t), j = CGPoint(x:w-d,y:t)
            let k = CGPoint(x:w-d,y:h-t), l = CGPoint(x:d,y:h-t)
            face([a,b,c,e],lit ? .orange : .black,lit ? paper : Color(red:0.35,green:0.16,blue:0.075))
            face([a,i,l,e],ink,lit ? brass : oak)
            face([b,c,k,j],.black,lit ? .orange : oak.opacity(0.55))
            face([e,l,k,c],ink,lit ? paper : oak)
            face([a,b,j,i],.black.opacity(0.84),.clear)
            face([a,b,c,e],.black.opacity(lit ? 0.23 : 0.52),.clear)
            g.fill(Path(CGRect(x:0,y:h-1,width:w,height:1)),with:.color(brass.opacity(0.8)))
        }.shadow(color:lit ? .orange : .clear,radius:4)
    }
}

private struct Plate:View {
    var pins = true
    var body:some View {
        RoundedRectangle(cornerRadius:2)
            .fill(LinearGradient(colors:[brass,paper,brass,Color(red:0.78,green:0.5,blue:0.19)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:2).strokeBorder(ink.opacity(0.6),lineWidth:0.7))
            .overlay {
                if pins {
                    HStack {
                        Circle().frame(width:2.5,height:2.5)
                        Spacer()
                        Circle().frame(width:2.5,height:2.5)
                    }.padding(.horizontal,4).foregroundStyle(ink.opacity(0.7))
                }
            }.shadow(color:.black.opacity(0.65),radius:1,y:1)
    }
}

private struct PortTile:View {
    let c:TileContext
    @ObservedObject var model = Mailroom.shared
    var body:some View {
        let p = c.isPreview ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? nil : Port.wall.first { $0.id == 443 }) : model.book.selected
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let loading = c.isPreview ? c.previewState == .loading : !model.ready && !failed
        let full = c.tier == .full
        let glyph = c.tier == .glyph
        let wide = c.edge == .bottom
        let h = c.size.height, w = c.size.width
        let rim:CGFloat = full ? max(3,h*0.055) : 1.5
        let opening = wide ? w*0.74 : w-2*rim
        let lip = full ? max(17,h*0.27) : max(12,h*0.46)
        let depth = h-rim-lip
        let label = failed ? "Retry" : loading ? (glyph ? "Wait" : "Loading") : "Ports"
        let value = p.map { String($0.id) } ?? label
        let numberSize = full ? depth*0.66 : lip*0.83
        let shape = RoundedRectangle(cornerRadius:min(6,h*0.12))
        VStack(spacing:0) {
            HStack(spacing:rim) {
                if wide { Hole(lit:false) }
                Hole(lit:c.isPopupOpen)
                    .frame(width:opening)
                    .overlay {
                        if full, p != nil {
                            let row = wide && value.count < 4
                            let arrangement = row ? AnyLayout(HStackLayout(spacing:2)) : AnyLayout(VStackLayout(spacing:0))
                            arrangement {
                                Letter().frame(width:depth*(row ? 0.62 : 0.54))
                                Text(value)
                                    .font(.system(size:row ? numberSize : depth*0.53,weight:.heavy,design:.rounded))
                                    .fontWidth(.condensed).minimumScaleFactor(0.68)
                                    .foregroundStyle(c.isPopupOpen ? ink : paper)
                            }.padding(.horizontal,3)
                        } else {
                            Letter().frame(width:depth*1.18).offset(y:depth*0.06)
                        }
                    }
                if wide { Hole(lit:false) }
            }.frame(height:depth).padding(.top,rim).padding(.horizontal,wide ? 0 : rim)
            ZStack {
                Rectangle().fill(grain)
                if full, let p {
                    ViewThatFits(in:.horizontal) {
                        Text(p.name).font(.system(size:min(16,lip*0.61),weight:.bold)).fixedSize()
                        Text(p.name).font(.system(size:10,weight:.bold)).fontWidth(.condensed).fixedSize()
                        Text("Port").font(.system(size:11,weight:.bold))
                    }.frame(width:opening-16,height:lip-3)
                    .padding(.horizontal,8).background(Plate())
                } else {
                    Text(value)
                        .font(.system(size:p == nil ? min(14,numberSize) : numberSize,weight:.heavy,design:.rounded))
                        .fontWidth(.condensed).minimumScaleFactor(0.75)
                        .frame(width:opening-5,height:lip-1)
                        .padding(.horizontal,2).background(Plate(pins:false))
                }
            }.frame(height:lip).foregroundStyle(ink)
        }.lineLimit(1).frame(width:w,height:h)
        .background(wood).clipShape(shape)
        .overlay(shape.strokeBorder(c.isHovered ? .white : brass.opacity(0.46),lineWidth:c.isHovered ? 1.5 : 0.6))
        .brightness(c.isPressed ? -0.22 : 0)
        .tileValue(p.map { "Port \($0.id) \($0.name)" } ?? label)
    }
}

private struct MailSlot:View {
    let port:Port
    let lit:Bool
    let starred:Bool
    let preview:Bool
    @State private var delivery = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body:some View {
        VStack(spacing:0) {
            Hole(lit:lit).frame(height:30)
                .overlay {
                    HStack(spacing:3) {
                        Letter().frame(width:25).offset(y:3)
                                .opacity(lit ? 1 : 0)
                                .keyframeAnimator(initialValue:CGFloat.zero,trigger:delivery) { content, y in
                                    content.offset(y:reduce ? 0 : y)
                                } keyframes: { _ in
                                    MoveKeyframe(-30)
                                    CubicKeyframe(0,duration:0.19,startVelocity:0,endVelocity:210)
                                    CubicKeyframe(-4,duration:0.08,startVelocity:-94,endVelocity:0)
                                    CubicKeyframe(0,duration:0.1)
                                }
                                .frame(width:lit ? 25 : 0)
                        Text(String(port.id)).font(.system(size:18,weight:.bold,design:.rounded))
                            .minimumScaleFactor(0.78)
                        if starred { Image(systemName:"star.fill").font(.system(size:10)).foregroundStyle(lit ? ink : brass) }
                    }.padding(.horizontal,5).foregroundStyle(lit ? ink : paper)
                }.clipped()
            Rectangle().fill(grain).frame(height:21)
                .overlay {
                    Text(port.name).font(.system(size:11,weight:.bold)).foregroundStyle(ink)
                        .minimumScaleFactor(0.92).frame(maxWidth:.infinity)
                        .padding(.horizontal,8).frame(height:16)
                        .background(Plate()).padding(.horizontal,6)
                }
        }.lineLimit(1)
        .onChange(of:lit,initial:true) { _,selected in
            if selected && !reduce && !preview { delivery &+= 1 }
        }
    }
}
private struct PostOffice:View {
    let c:PopupContext
    @ObservedObject var model = Mailroom.shared
    var body:some View {
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let loading = c.isPreview ? c.previewState == .loading : !model.ready && !failed
        VStack(spacing:10) {
            HStack {
                Letter().frame(width:32)
                Text("Port Pigeonholes").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Text("OFFLINE DIRECTORY").tracking(1.3).font(.system(size:10,weight:.bold)).foregroundStyle(brass)
            }
            if failed || loading {
                Spacer()
                Letter().frame(width:60)
                Text(failed ? "Couldn’t read the saved directory." : "Opening the directory…")
                if failed { Button("Try again") { model.load() }.buttonStyle(.bordered) }
                Spacer()
            } else if c.isPreview {
                previewDirectory
            } else {
                if !model.warning.isEmpty {
                    HStack {
                        Text(model.warning)
                        if model.warning.hasPrefix("Changes") { Button("Retry save") { model.flush() } }
                    }
                }
                DirectoryView(book:Binding(get:{model.book},set:{model.update($0)}))
            }
        }.foregroundStyle(paper).padding(16).frame(width:c.size.width,height:c.size.height)
        .background(ink.gradient)
    }
    var previewDirectory:some View {
        var sample = Book()
        if c.previewState != .empty {
            sample.search("443")
            sample.stars = [22,53,443]
        }
        sample.composing = c.previewExample == "Add port"
        return DirectoryView(book:.constant(sample),preview:true)
    }
}
private struct DirectoryView:View {
    @Binding var book:Book
    var preview = false
    @State private var favourites = false
    @State private var copied = ""
    @Environment(\.accessibilityReduceMotion) var reduce
    @FocusState var focused:Bool
    var current:Port? {
        let p = book.query.clean.isEmpty ? book.selected : book.match(book.query)
        if favourites, let p, !book.stars.contains(p.id) { return nil }
        return p
    }
    var body:some View {
        if book.composing { editor }
        else {
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("Port number or service",text:Binding(get:{book.query},set:{ input in
                    favourites = false
                    book.search(input)
                })).textFieldStyle(.plain).focused($focused)
                if !book.query.isEmpty {
                    Button { book.query = ""; focused = true } label: { Image(systemName:"xmark.circle.fill").frame(width:22,height:24) }.accessibilityLabel("Clear search")
                }
                Button { favourites.toggle(); book.query = "" } label: {
                    Label(favourites ? "All ports" : "Favourites",systemImage:favourites ? "square.grid.2x2" : "star.fill")
                }.foregroundStyle(brass)
                Button("Add port") {
                    if book.draft.editing != nil { book.draft = Draft() }
                    if let n = Port.parse(book.query), current == nil { book.draft.number = String(n) }
                    book.composing = true
                }.padding(.horizontal,10).padding(.vertical,6).background(brass,in:Capsule()).foregroundStyle(ink)
            }.buttonStyle(.plain).padding(7).background(.black.opacity(0.32),in:RoundedRectangle(cornerRadius:9))
            .onAppear { focused = true }
            wall
            note.frame(height:158).frame(maxWidth:.infinity).background(paper.gradient,in:RoundedRectangle(cornerRadius:9)).foregroundStyle(ink)
        }
    }
    var wall:some View {
        let list = book.ports.filter { !favourites || book.stars.contains($0.id) }
        let selected = current?.id
        return ScrollViewReader { reader in
            ScrollView {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:5),spacing:1) {
                    ForEach(list) { port in
                        let lit = port.id == selected
                        Button {
                            book.search(String(port.id))
                        } label: {
                            MailSlot(port:port,lit:lit,starred:book.stars.contains(port.id),preview:preview)
                        }.buttonStyle(.plain).id(port.id)
                    }
                }.padding(7)
            }.background(wood,in:RoundedRectangle(cornerRadius:10))
            .overlay { if list.isEmpty { Text("Star a service on its letter to pin it here.") } }
            .onAppear { if let selected { reader.scrollTo(selected,anchor:.center) } }
            .onChange(of:selected) { _,n in
                copied = ""
                if let n { reader.scrollTo(n,anchor:.center) }
            }
        }
    }
    @ViewBuilder var note:some View {
        if let p = current {
            let starred = book.stars.contains(p.id)
            VStack(alignment:.leading,spacing:7) {
                HStack {
                    Text(String(p.id)).font(.title2.bold())
                    ScrollView(.horizontal) { Text(p.name).font(.title2.bold()).fixedSize() }
                    if book.custom.contains(p) {
                        Button("Edit") {
                            book.draft = Draft(number:String(p.id),name:p.name,purpose:p.purpose,transport:p.transport,privacy:p.privacy,editing:p.id)
                            book.composing = true
                        }
                    }
                    Button {
                        if starred { book.stars.remove(p.id) } else { book.stars.insert(p.id) }
                    } label: { Image(systemName:starred ? "star.fill" : "star").font(.title2).frame(width:28,height:26) }
                    .accessibilityLabel(starred ? "Remove favourite" : "Add favourite")
                }.frame(height:27)
                HStack(spacing:12) {
                    Text(p.transport.rawValue).bold()
                    Text(Port.band(p.id))
                    Label(p.privacy.rawValue,systemImage:p.privacy == .yes ? "lock.fill" : p.privacy == .no ? "lock.open" : "questionmark.circle")
                }
                ScrollView { Text(p.purpose).font(.system(size:14,design:.serif)).frame(maxWidth:.infinity,alignment:.leading) }.id(p.id)
                HStack {
                    Text(copied == "Copy failed" ? copied : "Copy rule").bold()
                    ForEach(p.lines,id:\.self) { line in
                        Button {
                            Task {
                                do { try await DM.copy(line); copied = line }
                                catch { copied = "Copy failed" }
                            }
                        } label: {
                            Label(line,systemImage:copied == line ? "checkmark" : "doc.on.doc").padding(.horizontal,10).frame(height:27).background(ink.opacity(0.1),in:Capsule())
                        }
                    }
                }
            }.buttonStyle(.plain).padding(13)
        } else {
            VStack(spacing:7) {
                Image(systemName:"envelope.open").font(.title)
                if favourites { Text("Choose a favourite to read its letter.") }
                else if book.query.clean.isEmpty { Text("Type a number or service, or choose a pigeonhole.") }
                else if let n = Port.parse(book.query) {
                    Text("\(String(n))  ·  \(Port.band(n))").font(.headline)
                    Text(n == 0 ? "Reserved port" : "No local entry. Choose Add port to file one.")
                } else { Text("No match. Try a service name or a number from 0 to 65535.") }
            }
        }
    }
    var editor:some View {
        VStack(alignment:.leading,spacing:16) {
            Text(book.draft.editing == nil ? "New pigeonhole" : "Edit pigeonhole").font(.title2.bold())
            Text("Port number").bold()
            TextField("1 to 65535",text:$book.draft.number)
            Text("Service name").bold()
            TextField("Name",text:$book.draft.name)
            Text("What it does").bold()
            TextField("Purpose",text:$book.draft.purpose,axis:.vertical).lineLimit(2...5)
            Picker("Transport",selection:$book.draft.transport) {
                ForEach(Transport.allCases,id:\.self) { Text($0.rawValue) }
            }.pickerStyle(.segmented)
            Picker("Encryption",selection:$book.draft.privacy) {
                ForEach(Privacy.allCases,id:\.self) { Text($0.rawValue) }
            }
            Text(book.problem ?? "Ready to file").foregroundStyle(brass)
            HStack {
                Button("Cancel") { book.composing = false; book.draft = Draft() }
                Spacer()
                Button("Save port") { book.file(); favourites = false }.disabled(book.problem != nil).keyboardShortcut(.defaultAction)
            }
            Spacer()
        }.padding(20).background(wood,in:RoundedRectangle(cornerRadius:12))
    }
}
