import SwiftUI
import DockMagicKit
import AppKit

struct Workshop: View {
    let c:PopupContext
    @ObservedObject var m = ScopeModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var message = ""
    var p:Pattern { c.isPreview ? Pattern.sample(c.previewExample,empty:c.previewState == .empty) : m.pattern }
    var body:some View {
        VStack(spacing:8) {
            HStack {
                Text("Mirror Scope").font(.system(size:25,weight:.medium,design:.serif)).foregroundStyle(brass)
                Spacer()
                key("Save PNG",true) { export(p) }.disabled(!m.ready && !c.isPreview)
                    .keyboardShortcut("s")
            }
            Eye(p:p,lift:m.lift)
                .frame(width:330,height:330)
                .shadow(color:.black.opacity(0.65),radius:6,y:4)
                .accessibilityLabel("Kaleidoscope with \(p.filling.rawValue.lowercased())")
            HStack {
                key("↶",false){m.turn(-0.32,reduce:reduce)}.accessibilityLabel("Turn left")
                Spacer()
                if c.isPreview && c.previewState == .failed || !c.isPreview && !m.warning.isEmpty {
                    Button((c.isPreview ? "Couldn’t read your scope":m.warning)+" · Retry") {
                        if m.ready {m.save()} else { Task { await m.load() } }
                    }.foregroundStyle(brass)
                } else {
                    Text((c.isPreview ? c.previewState == .loading : !m.ready) ? "Opening scope…" : message.isEmpty ? "Scroll on the Dock to turn" : message)
                }
                Spacer()
                key("↷",false){m.turn(0.32,reduce:reduce)}.accessibilityLabel("Turn right")
            }
            VStack(spacing:9) {
                HStack {
                    Text("Inside").frame(width:64,alignment:.leading)
                    ForEach(Filling.allCases,id:\.self) { f in
                        key(f.rawValue,p.filling == f){m.change{$0.filling = f}}
                    }
                    Spacer(minLength:0)
                }
                HStack {
                    Text("Mirrors").frame(width:64,alignment:.leading)
                    ForEach([6,8],id:\.self) { n in key("\(n)",p.mirrors == n){m.change{$0.mirrors = n}} }
                    Spacer()

                }
                HStack(spacing:9) {
                    Text("Your colours").foregroundStyle(brass)
                    ForEach(p.colors,id:\.self) { x in
                        Button { m.change{$0.colors.removeAll{$0 == x}} } label:{
                            Circle().fill(Color(x)).frame(width:25,height:25)
                                .overlay(Circle().stroke(brass))
                                .overlay(Image(systemName:"xmark").font(.system(size:10,weight:.bold)).foregroundStyle(.white).shadow(color:.black,radius:1))
                        }.accessibilityLabel("Remove colour \((p.colors.firstIndex(of:x) ?? 0)+1)")
                    }
                    Spacer(minLength:0)
                    if p.colors.isEmpty { Text("Mix a colour below").font(.system(size:12)) }
                }.frame(height:26)
                HStack(spacing:12) {
                    VStack(spacing:1) {
                        ForEach(0..<3,id:\.self) { index in
                            HStack {
                                Text(["Hue","Tint","Light"][index]).font(.system(size:12)).frame(width:35,alignment:.leading)
                                track(index)
                            }
                        }
                    }
                    Circle().fill(Color(p.ink)).frame(width:34,height:34).overlay(Circle().stroke(brass,lineWidth:2))
                    let full = p.colors.count >= 8, exists = p.colors.contains(p.ink)
                    key(full ? "Full" : exists ? "Added" : "Add",!full && !exists) { m.change{$0.add(p.ink)} }.disabled(full || exists)
                }
            }.disabled(!c.isPreview && !m.ready)
        }
        .font(.system(size:14,weight:.medium,design:.serif))
        .buttonStyle(.plain).foregroundStyle(Color(0xffefd0))
        .padding(.horizontal,20)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background {
            Canvas { g,s in
                g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(night))
                g.translateBy(x:s.width/2,y:s.height/2)
                g.scaleBy(x:2.5,y:2.5)
                marble(&g)
            }
            .overlay(LinearGradient(colors:[night.opacity(0.93),night.opacity(0.45),night.opacity(0.98),night],startPoint:.top,endPoint:.bottom))
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(brass.opacity(0.5)).padding(5))
        }
        .task { if !c.isPreview {await m.load()} }
        .onChange(of:m.pattern) {_,_ in message = ""}
    }
    func key(_ text:String,_ selected:Bool,_ action:@escaping ()->Void)->some View {
        Button(action:action) {
            Text(text).font(.system(size:text.hasPrefix("↶") || text.hasPrefix("↷") ? 19:14,weight:.semibold,design:.serif))
                .padding(.horizontal,13).frame(minWidth:40,minHeight:29)
                .foregroundStyle(selected ? night:brass)
                .background(Capsule().fill(LinearGradient(colors:selected ? [Color(0xffedbb),Color(0xdca458)] : [Color(0x21444b),night],startPoint:.top,endPoint:.bottom)))
                .overlay(Capsule().strokeBorder(brass.opacity(0.63)))
                .contentShape(Capsule())
        }
    }
    func track(_ i:Int)->some View {
        let colors = (0...12).map { j -> Color in
            var d = p.draft
            d[i] = Double(j)/12
            return Color(hue:d[0],saturation:i == 0 ? 1:d[1],brightness:i == 0 ? 1:d[2])
        }
        return GeometryReader { geo in
            let w = max(1,geo.size.width-14)
            ZStack(alignment:.leading) {
                Capsule().fill(LinearGradient(colors:colors,startPoint:.leading,endPoint:.trailing)).frame(height:9).overlay(Capsule().stroke(brass.opacity(0.5)))
                Circle().strokeBorder(.white,lineWidth:2).frame(width:14,height:14).shadow(color:.black,radius:1).offset(x:w*p.draft[i])
            }.frame(height:20).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { e in
                    m.change{$0.draft[i] = max(0,min(1,(e.location.x-7)/w))}
                })
        }.frame(height:20)
    }
    func export(_ snapshot:Pattern) {
        guard let data = Self.png(snapshot,lift:m.lift) else {message = "Couldn’t draw PNG";return}
        send(data)
    }
    static func png(_ snapshot:Pattern,lift:Double)->Data? {
        let renderer = ImageRenderer(content:Eye(p:snapshot,lift:lift).frame(width:330,height:330))
        renderer.scale = 5
        guard let cg = renderer.cgImage else {return nil}
        return NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])
    }
    func send(_ data:Data) {
        Task {
            do { _ = try await DM.saveFile(name:"Mirror Scope.png",data:data); message = "PNG sent to Save dialog" }
            catch {message = "PNG wasn’t saved"}
        }
    }
}
