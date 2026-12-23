import DockMagicKit
import SwiftUI

struct RetainerBunker: DockWidget {
    let id = "retainer-bunker"
    let name = "Retainer Bunker"
    let symbol = "tram.fill"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing: PopupSizing {
        let size = CGSize(width:492,height:572)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] {[.empty,.failed,.loading]}
    var previewExamples:[String] {["Running","Firebox","Overage","Log hours","New client"]}
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Panel(c:c) }
}
@MainActor func model(_ preview:Bool,_ state:PreviewState?,_ example:String?)->Engine {
    if !preview {return Engine.shared}
    let e = Engine()
    e.status = state == .failed ? "Read error" : state == .loading ? "Loading":""
    if state != .empty && e.status.isEmpty {
        let date = calendar.date(from:DateComponents(year:2026,month:6,day:18,hour:12)) ?? Date()
        e.now = date
        var a = Client("Elm",Terms(base:24,day:1,rate:125,cap:4),date)
        a.current.logs = [Work(date:date,amount:4,note:"Launch copy"),Work(date:date.addingTimeInterval(-86400),amount:example=="Overage" ? 22:11.5,note:"Campaign strategy")]
        let b = Client("Cobalt",Terms(base:40,day:10,rate:95,cap:6),date)
        if example=="Running" {
            a.run = Run(start:date.addingTimeInterval(-2520),checkpoint:date,note:"Campaign review")
        }
        e.book.clients = [a,b]
        if example=="Log hours" {e.book.draft = Draft(client:a.id,period:a.current.id,date:date)}
        if example=="New client" {e.book.draft = Draft()}
    }
    return e
}
struct Face:View {
    let c:TileContext
    @ObservedObject var e:Engine
    init(c:TileContext) {self.c = c; e = model(c.isPreview,c.previewState,c.previewExample)}
    var body:some View {
        let client = e.book.tight(e.now)
        let p = client?.live(e.now)
        let running = e.book.clients.filter{$0.run != nil}
        let engine = CoalScene(p:p,running:!running.isEmpty,change:e.tileMotion(client),
                               previewHeat:c.isPreview && c.previewExample=="Firebox" ? 1:0)
        let w = c.size.width, h = c.size.height
        let bottom = c.edge == .bottom
        let full = c.tier == .full
        let glyph = c.tier == .glyph
        let hot = (p?.left ?? 0)<0
        let status = e.unsaved ? "Unsaved" : e.status.isEmpty ? "Add client" : e.status
        let title = client?.name ?? status
        let edge = c.isPressed ? cream : c.isPopupOpen ? mint : c.isHovered ? brass : hot ? ember : teal
        ZStack {
            RoundedRectangle(cornerRadius:min(13,h*0.23)).fill(LinearGradient(colors:[c.isPressed ? copper:c.isHovered ? teal:iron,Color.black],startPoint:.top,endPoint:.bottom))
            RoundedRectangle(cornerRadius:min(13,h*0.23)).strokeBorder(edge,lineWidth:c.isPressed || c.isPopupOpen ? 2:1)
            if bottom {
                HStack(spacing:3) {
                    engine.frame(width:w*(glyph ? 0.36:full && w<180 ? 0.41:0.46))
                    VStack(alignment:.leading,spacing:0) {
                        Text(title).font(.system(size:full ? 13:10,weight:.semibold)).foregroundStyle(brass)
                        if let p {
                            value(p,full ? min(32,h*0.32):glyph ? 12:16,glyph)
                            if full {
                                let detail = w>210 ? "Retainer • "+p.pace(e.now) : p.pace(e.now)
                                let timing = running.count>1 ? "● "+String(running.count)+" timers" :
                                    running.first?.id == client?.id ? "● Running" : "● "+(running.first?.name ?? "")
                                Text(e.unsaved ? "Unsaved":running.isEmpty ? detail : timing)
                                    .font(.system(size:w>210 ? 14:11,weight:.medium)).foregroundStyle(running.isEmpty ? mint:brass)
                            }
                        } else if !glyph {Text(full ? "Retainer Bunker":"Retainer").font(.system(size:full ? 12:10))}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,4).padding(.vertical,2)
            } else if full || h>=48 {
                VStack(spacing:0) {
                    engine
                    Text(title).font(.system(size:12,weight:.semibold)).foregroundStyle(brass)
                    if let p {value(p,full ? 17:14,false)}
                    else {Text("Retainer").font(.system(size:11))}
                }.padding(.horizontal,4).padding(.vertical,3)
            } else if let p {
                let top = glyph ? CGFloat(10):h*0.45
                let pic = glyph ? CGFloat(11):w*0.36
                VStack(spacing:0) {
                    HStack(spacing:1) {
                        engine.frame(width:pic,height:top)
                        Text(String(title.prefix(max(1,Int((w-pic-5)/6)))))
                            .font(.system(size:10,weight:.semibold).width(.condensed))
                            .foregroundStyle(brass).frame(width:w-pic-5,height:top)
                    }.frame(height:top)
                    value(p,glyph ? 11:13,true)
                        .frame(width:w-5,height:h-top-2)
                }.frame(width:w,height:h)
            } else {
                VStack(spacing:0) {
                    CoalScene(p:nil).frame(height:h-13)
                    Text(e.status.isEmpty ? "Add":e.status=="Loading" ? "Wait":"Error")
                        .font(.system(size:10,weight:.medium)).frame(height:11)
                }
            }
        }.foregroundStyle(cream).lineLimit(1)
        .tileValue(title+" "+(p?.balance ?? "")+(running.isEmpty ? "":" • Timing "+running.map(\.name).joined(separator:", ")))
        .task {if !c.isPreview {await e.load()}}
    }
    func value(_ p:Period,_ size:CGFloat,_ short:Bool)->some View {
        let prefix = p.left<0 ? "−":""
        return ViewThatFits(in:.horizontal) {
            Text(p.balance).fixedSize()
            Text(prefix+hours(p.left)).fixedSize()
            Text(prefix+hours(p.left)).fontWidth(.compressed).fixedSize()
            Text(prefix+abs(p.left).formatted(.number.locale(english).notation(.compactName).precision(.fractionLength(0)))+"h").font(.system(size:max(10,size*0.8),weight:.bold).width(.compressed)).minimumScaleFactor(0.88)
        }.font(.system(size:size,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(p.left<0 ? ember:cream)
    }
}
