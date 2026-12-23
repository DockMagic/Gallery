import DockMagicKit
import SwiftUI

struct ImmersionJar: DockWidget {
    let id = "immersion-jar"
    let name = "Immersion Jar"
    let symbol = "book"
    var tileWidth:TileWidth { .extraWide }
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {
        let size = CGSize(width:500,height:634)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewExamples:[String] {["History","Settings","Log session","Languages"]}
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Desk(c:c) }
}
struct Snapshot {
    let book:Journal
    let status:String
    @MainActor init(_ model:Shelf,_ preview:Bool,_ state:PreviewState?) {
        book = preview ? (state == .empty || state == .failed || state == .loading ? Journal() : Journal.example(model.today)) : model.book
        status = preview ? (state == .loading ? "Opening" : state == .failed ? "Retry" : "") :
            (!model.error.isEmpty ? (model.ready ? "Unsaved":"Retry") : model.ready ? "" : "Opening")
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model = Shelf.shared
    var body:some View {
        let snap = Snapshot(model,c.isPreview,c.previewState)
        let l = snap.book.current
        let day = model.today
        let list = l.week(day)
        let status = snap.status.isEmpty && l.sessions.isEmpty ? "Log study" : snap.status
        let total = duration(list.reduce(0){$0+$1.minutes})
        let low = l.least(day).first
        let note = low?.rawValue ?? (l.range(day-13,day).isEmpty ? "Start today":"Balanced")
        let side = c.edge != .bottom
        let full = c.tier == .full
        let h = c.size.height
        let w = c.size.width
        let stacked = side && full
        let small = side && !full
        let size = full ? min(26,h*0.32) : c.tier == .glyph ? 12.0 : 15.0
        let jarH = w < 46 ? h-3 : stacked ? h*0.43 : small ? min(h-3,w*0.46) : h-4
        let value = status.isEmpty ? total : status
        let art = Jar(entries:snap.status.isEmpty ? list : [],last:model.last).frame(width:jarH*0.68,height:jarH)
        let number = Text(value).font(.system(size:status.isEmpty ? size:12,weight:.bold,design:.rounded)).monospacedDigit().minimumScaleFactor(0.72)
        let title = Text(l.name.count > (side ? 9:11) ? String(l.name.prefix(5))+"…" : l.name).font(.system(size:full && !side && w>175 ? 13:10,weight:.semibold)).foregroundStyle(pearl).minimumScaleFactor(0.8)
        let focus = Text(low == nil ? note : "↓ "+note).font(.system(size:full && !side && w>175 ? 12:10,weight:.semibold)).foregroundStyle(low?.color ?? mint)
        Group {
            if stacked {
                VStack(spacing:0) {
                    HStack(spacing:1){
                        art
                        VStack(spacing:0){title;Text("This week").font(.system(size:10)).foregroundStyle(mint)}
                    }
                    number
                    if status.isEmpty {focus}
                }
            } else if small {
                if w < 46 {
                    VStack(spacing:-1){
                        Text(l.name.count > 8 ? String(l.name.prefix(5))+"…" : l.name).font(.system(size:10,weight:.medium).width(.compressed)).minimumScaleFactor(0.9)
                        HStack(spacing:1){
                            if let low, status.isEmpty { Cue(skill:low,size:9) } else {Jar(entries:snap.status.isEmpty ? list : [],last:model.last).frame(width:8,height:11)}
                            Text(status.isEmpty ? total : status == "Log study" ? "Log" : status == "Opening" ? "Wait":"Retry")
                                .font(.system(size:11,weight:.bold).width(.compressed)).minimumScaleFactor(0.8)
                        }
                    }
                } else if w < 62 {
                    VStack(spacing:0){
                        title
                        HStack(spacing:1){
                            if let low, status.isEmpty { Cue(skill:low,size:13) } else {Jar(entries:snap.status.isEmpty ? list : [],last:model.last).frame(width:12,height:17)}
                            Text(status.isEmpty ? total : status == "Log study" ? "Log" : status == "Opening" ? "Wait":"Retry")
                                .font(.system(size:13,weight:.bold).width(.condensed)).minimumScaleFactor(0.76)
                        }
                    }
                } else {
                    VStack(spacing:2){
                        title
                        HStack(spacing:2){
                            if let low, status.isEmpty {Cue(skill:low,size:17)} else {art.frame(height:21)}
                            number
                        }
                    }
                }
            } else {
                HStack(spacing:full ? 4:1){
                    art
                    VStack(alignment:.leading,spacing:0){
                        title
                        HStack(spacing:2){
                            number
                            if !full,let low,status.isEmpty {Cue(skill:low,size:min(16,h*0.39))}
                        }
                        if full && status.isEmpty {Text("This week").font(.system(size:10)).foregroundStyle(mint)}
                    }
                    if full && status.isEmpty {
                        Spacer(minLength:0).frame(maxWidth:w < 175 ? 0:nil)
                        VStack(spacing:2){
                            if w >= 215 {Text("Least · 14 days").font(.system(size:11)).foregroundStyle(pearl)}
                            if let low { Charm(skill:low).frame(width:h*0.34,height:h*0.34) }
                            focus
                        }
                    } else if !full && w >= 133 && status.isEmpty {
                        focus
                    }
                }
            }
        }.lineLimit(1).foregroundStyle(.white).padding(.horizontal,small ? 1:4)
        .frame(width:w,height:h)
        .background(LinearGradient(colors:[c.isPressed ? ink:c.isHovered ? sea.opacity(0.8):sea,ink],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(c.isPopupOpen ? gold:mint.opacity(c.isHovered ? 0.95:0.28),lineWidth:c.isPopupOpen ? 2:1))
        .tileValue("\(l.name), \(value) this week, \(list.count) sessions, \(note)")
    }
}

struct Cue:View {
    let skill:Skill
    let size:CGFloat
    var body:some View {
        HStack(spacing:0){
            Canvas { g,s in
                let x = s.width/2
                var p = Path()
                p.move(to:.init(x:x,y:1))
                p.addLine(to:.init(x:x,y:s.height-1))
                p.move(to:.init(x:0.8,y:s.height-x-1))
                p.addLine(to:.init(x:x,y:s.height-1))
                p.addLine(to:.init(x:s.width-0.8,y:s.height-x-1))
                g.stroke(p,with:.color(skill.color),style:StrokeStyle(lineWidth:1.5,lineCap:.round,lineJoin:.round))
            }.frame(width:size*0.59,height:size*0.86)
            Charm(skill:skill).frame(width:size,height:size)
        }.fixedSize().accessibilityLabel("Least practice in 14 days, "+skill.rawValue)
    }
}
