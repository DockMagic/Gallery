import SwiftUI
import DockMagicKit

struct Walnut: View {
    var body: some View {
        Canvas { ctx,s in
            for j in 0..<Int(s.height) {
                let y = CGFloat(j)
                var p = Path()
                p.move(to:CGPoint(x:0,y:y))
                p.addCurve(to:CGPoint(x:s.width,y:y+sin(y)*3),control1:CGPoint(x:200,y:y+sin(y/14)*12),control2:CGPoint(x:420,y:y+cos(y/9)*10))
                ctx.stroke(p,with:.color((j%3 == 0 ? Color.orange : Color.black).opacity(0.09+0.07*cos(Double(y)*17))),lineWidth:0.8)
            }
        }.background(LinearGradient(colors:[ink,Color(red:0.45,green:0.2,blue:0.10),ink],startPoint:.leading,endPoint:.trailing))
    }
}
struct Rack: View {
    let c: PopupContext
    @ObservedObject var desk = Desk.shared
    @FocusState var searching: Bool
    var failed: Bool { c.isPreview ? c.previewState == .failed : desk.failed }
    var ready: Bool { c.isPreview ? !failed && c.previewState != .loading : desk.ready }
    var book: Ledger {
        if !c.isPreview { return desk.book }
        return ready && c.previewState != .empty ? Ledger(last:401,pins:[200,401,404,503]) : Ledger()
    }
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var origin = Journey.destination
    @State private var progress = 1.0
    @State private var trip = UUID()

    func choose(_ n:Int) {
        guard n != book.last else { return }
        let floor = n/100
        let keys = Room.find(book.query).filter { $0.floor == floor }
        let index = keys.firstIndex { $0.id == n }
        let row = (index ?? 0)/15
        let col = (index ?? 0)%15
        let pitch = spacing(keys.count)
        let extra = floor == 5 ? 56 : 0
        let y = 112 + 62 * (floor - 1) + extra + 56 * row
        origin = CGPoint(x:104 + pitch * (CGFloat(col) + 0.5), y:CGFloat(y))
        progress = reduced || index == nil ? 1 : 0
        trip = UUID()
        desk.book.pick(n)
        desk.save()
    }
    func spacing(_ count:Int) -> CGFloat { min(60,600/CGFloat(max(1,min(count,15)))) }
    func label(_ title:String) -> some View {
        Text(title).font(.system(size:11,weight:.bold)).tracking(1.2)
    }
    var body: some View {
        let matches = Room.find(book.query)
        VStack(spacing:8) {
            HStack(spacing:12) {
                Text("Status Hotel").font(.system(size:26,weight:.bold,design:.serif)).foregroundStyle(brass)
                Spacer()
                HStack {
                    Image(systemName:"magnifyingglass")
                    TextField("",text:Binding(get:{book.query},set:{ desk.book.query = $0; desk.save() }),prompt:Text("Find HTTP codes · 401, teapot, redirect").foregroundColor(ink.opacity(0.72)))
                        .textFieldStyle(.plain).focused($searching)
                        .onSubmit { if let first = matches.first { choose(first.id) } }
                    if !book.query.isEmpty {
                        Button { desk.book.query = ""; desk.save(); searching = true } label: {
                            Image(systemName:"xmark.circle.fill").frame(width:22,height:22)
                        }.accessibilityLabel("Clear search")
                    }
                }.font(.system(size:14)).padding(.horizontal,10).frame(width:374,height:34)
                    .foregroundStyle(ink).background(ivory,in:RoundedRectangle(cornerRadius:6))
                    .overlay(RoundedRectangle(cornerRadius:6).stroke(gold,lineWidth:2))
                    .environment(\.colorScheme,.light).disabled(!ready)
            }
            HStack {
                label("FRONT DESK").foregroundStyle(gold)
                if book.pins.isEmpty {
                    Text(ready ? "Pin a guest card to keep its key here." : "Saved keys").foregroundStyle(ivory)
                } else {
                    ScrollView(.horizontal,showsIndicators:true) {
                        HStack {
                            ForEach(book.pins,id:\.self) { n in
                                Button { choose(n) } label: {
                                    Text(String(n)).bold().foregroundStyle(ink).frame(width:48,height:24).background(brass,in:Capsule())
                                }
                            }
                        }
                    }.frame(height:31)
                }
                Spacer(minLength:0)
            }.padding(.horizontal,12).frame(height:38).background(teal,in:RoundedRectangle(cornerRadius:6))
            VStack(spacing:0) {
                ForEach(1...5,id:\.self) { f in
                    shelf(f,ready ? matches.filter { $0.floor == f } : [])
                }
            }.disabled(!ready)
            HStack {
                label(book.query.isEmpty ? "HTTP DIRECTORY" : "SEARCH RESULTS")
                Spacer()
                Text(!ready ? "Local directory" : matches.isEmpty ? "No keys found · Try a number or clear the search" : "\(matches.count) of \(Room.all.count) keys")
            }.foregroundStyle(ivory).frame(height:18)
            HStack(spacing:0) {
                if book.last != nil { Color.clear.frame(width:104) }
                guest.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading).padding(.horizontal,18)
                .foregroundStyle(ink)
                .background(LinearGradient(colors:[ivory,Color(red:0.94,green:0.81,blue:0.6)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:6).inset(by:5).stroke(ink.opacity(0.35)))
            }
        }.font(.system(size:13)).buttonStyle(.plain).padding(16).frame(width:720,height:700)
            .overlay(alignment:.topLeading) {
                if let n = book.last {
                    Hook().scaleEffect(2).position(x:68,y:536)
                    RoomKey(number:n).modifier(Flight(path:Journey(origin:origin),progress:reduced ? 1 : progress))
                        .id(trip).allowsHitTesting(false)
                        .task {
                            guard progress == 0, !reduced else { return }
                            do { try await Task.sleep(for:.milliseconds(18)) } catch { return }
                            withAnimation(.linear(duration:1.2)) { progress = 1 }
                        }
                }
            }
            .onChange(of:reduced) { _,on in if on { progress = 1 } }
            .background(Walnut()).overlay(RoundedRectangle(cornerRadius:15).inset(by:4).stroke(brass,lineWidth:1))
            .task { if !c.isPreview { await desk.load(); searching = desk.ready } }
    }
    func shelf(_ f:Int,_ rooms:[Room]) -> some View {
        HStack(spacing:0) {
            VStack(spacing:2) {
                Text("\(f)xx").font(.system(size:17,weight:.bold,design:.serif))
                Text(Room.floors[f]).font(.system(size:10,weight:.semibold))
            }.foregroundStyle(ink).frame(width:78,height:38).background(brass,in:RoundedRectangle(cornerRadius:4))
            VStack(alignment:.leading,spacing:0) {
                ForEach(0..<(f == 4 ? 2 : 1),id:\.self) { row in
                    HStack(spacing:0) {
                        ForEach(Array(rooms.dropFirst(row*15).prefix(15))) { r in
                            ZStack(alignment:.top) {
                                Hook()
                                if r.id != book.last {
                                    Button { choose(r.id) } label: {
                                        RoomKey(number:r.id).contentShape(Rectangle())
                                    }.accessibilityLabel("\(r.id) \(r.name)")
                                }
                            }.frame(width:spacing(rooms.count),height:56,alignment:.top)
                        }
                    }.frame(width:600,height:56,alignment:.leading)
                }
            }.padding(.leading,10)
        }.frame(maxWidth:.infinity).padding(.vertical,3)
        .background(LinearGradient(colors:[.black.opacity(0.56),.clear,.black.opacity(0.22)],startPoint:.top,endPoint:.bottom))
        .overlay(alignment:.bottom) { Rectangle().fill(LinearGradient(colors:[gold.opacity(0.8),ink,.black],startPoint:.top,endPoint:.bottom)).frame(height:4) }
    }
    @ViewBuilder var guest: some View {
        if failed {
            HStack {
                Text(ready ? "Changes haven’t been saved." : "Couldn’t open your saved keys. Your record is untouched.")
                Spacer()
                Button("Try again") { if ready { desk.save() } else { Task { await desk.load() } } }.padding(9).background(teal,in:Capsule()).foregroundStyle(ivory)
            }
        } else if !ready {
            Text("Opening the guest register…")
        } else if let r = Room.get(book.last) {
            let pinned = book.pins.contains(r.id)
            VStack(alignment:.leading,spacing:5) {
                HStack {
                    label("GUEST CARD").foregroundStyle(teal)
                    Spacer()
                    Button {
                        desk.book.toggle(r.id)
                        desk.save()
                    } label: {
                        Label(pinned ? "Unpin" : "Pin to front desk",systemImage:pinned ? "pin.slash" : "pin.fill")
                            .padding(.horizontal,12).frame(height:25).foregroundStyle(ivory).background(teal,in:Capsule())
                    }
                }
                Text("\(r.id)   \(r.name)").font(.system(size:22,weight:.bold,design:.serif))
                Text(r.meaning).font(.system(size:14))
                HStack { label("CAUSE").frame(width:70,alignment:.leading); Text(r.cause) }
                HStack { label("RETRY").frame(width:70,alignment:.leading); Text(r.retry) }
                HStack {
                    label("COMPARE").frame(width:70,alignment:.leading)
                    ForEach(r.related,id:\.self) { n in
                        Button { choose(n) } label: {
                            Text("\(n) \(Room.get(n)?.name ?? "")").font(.system(size:12,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.87)
                                .padding(.horizontal,9).frame(height:25).background(teal.opacity(0.13),in:Capsule()).foregroundStyle(teal)
                        }
                    }
                }
            }
        } else {
            VStack(alignment:.leading,spacing:10) {
                label("GUEST CARD").foregroundStyle(teal)
                Text("Pick a key to check in").font(.system(size:23,weight:.bold,design:.serif))
                Text("Choose a number above or search and press Return to open the first match.")
                Text("See what the response means, when to retry and which codes to compare.")
            }
        }
    }
}
