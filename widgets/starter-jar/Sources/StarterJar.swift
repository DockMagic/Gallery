import SwiftUI
import DockMagicKit

let pine=Color(red:0.045,green:0.16,blue:0.16)
let sage=Color(red:0.69,green:0.85,blue:0.79)
let oat=Color(red:1,green:0.93,blue:0.78)
let honey=Color(red:1,green:0.73,blue:0.37)
let coral=Color(red:1,green:0.44,blue:0.32)

struct StarterJar:DockWidget {
    let id="starter-jar", name="Starter Jar", symbol="cup.and.saucer"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {
        let size=CGSize(width:420,height:566)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Peaked","Fallen","Late","Learning","Plan","History"]}
    func tile(_ c:TileContext)->some View { JarTile(c:c) }
    func popup(_ c:PopupContext)->some View { Kitchen(c:c) }
}
struct Face {
    var b:Book
    var state:String
    let now:Date
    @MainActor init(_ j:Journal,_ preview:Bool,_ status:PreviewState?,_ example:String?,_ date:Date) {
        now=date
        b=j.book
        state=j.state
        if preview {
            b=Book()
            state=""
            switch status {
            case .loading:state="Loading"
            case .failed:state="Read error"
            case .empty:break
            default:
                let hours:Double=["Late","Peaked","Fallen"].contains(example ?? "") ? 8:4.5
                for i in 0..<(example=="Learning" ? 1:4) {
                    let d=date.addingTimeInterval(-hours*3600-Double(i)*86400)
                    var record=Feed(mix:Mix(),start:d,peak:i==0 ? nil:d.addingTimeInterval(Double(i+5)*3600))
                    record.id=UUID(uuidString:"00000000-0000-0000-0000-00000000000\(i)") ?? record.id
                    if i==0 {
                        if example=="Peaked" || example=="Fallen" {record.peak=date.addingTimeInterval(-7200)}
                        if example=="Fallen" {record.fall=date.addingTimeInterval(-900)}
                        b.alert=true
                    }
                    b.feeds.append(record)
                }
            }
        }
    }
    var elapsed:Double {max(0,now.timeIntervalSince(b.feeds.first?.start ?? now))}
    var late:Bool {(b.due ?? .distantFuture)<=now}
    var value:String { !state.isEmpty ? state : b.feeds.isEmpty ? "Log feed":age(elapsed) }
    var peak:String {
        guard let d=b.due else{return "Peak unknown"}
        return (late ? "Peak passed ":"Peak ")+stamp(d,day:false)
    }
    var fallen:Bool {b.feeds.first?.fall != nil}
    var peaked:Bool {b.feeds.first?.peak != nil && !fallen}
    var result:String {
        if fallen {return "Fallen · feed me"}
        if let d=b.feeds.first?.peak {return "Peaked "+age(now.timeIntervalSince(d))+" ago"}
        return peak
    }
    var rise:Double {b.level(at:now)}
}
struct Vessel:View, Animatable {
    var level:Double
    let fallen:Bool
    var animatableData:Double {get{level} set{level=newValue}}
    var body:some View {
        Canvas { g,size in
            let s=min(size.width/80,size.height/100)
            guard s>0 else{return}
            g.translateBy(x:(size.width-80*s)/2,y:(size.height-100*s)/2)
            g.scaleBy(x:s,y:s)
            let tiny=s<0.36
            func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double,_ colors:[Color],_ vertical:Bool=false) {
                let path=Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
                g.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:vertical ? x:x+w,y:vertical ? y+h:y)))
            }
            let glass=[sage,.white,pine.opacity(0.25),sage.opacity(0.4),.white.opacity(0.88),sage]
            box(11,10,58,21,5,glass)
            box(3,18,74,80,15,glass)
            box(6,21,68,73,12,[pine,sage.opacity(0.38),pine])
            let top=71-max(0,level)*37
            if fallen {
                for i in 0..<17 {
                    let x=9+Double(i)*3.6
                    let y=32+abs(x-40)*0.1
                    box(x,y,4,2+Double(i*7%5),1,[oat.opacity(0.85),honey.opacity(0.25)],true)
                }
            }
            if level>=0 {
                box(8,top,64,93-top,8,[.brown,honey,oat,honey,.brown])
                let dome=Path(ellipseIn:CGRect(x:8,y:top-5,width:64,height:16))
                g.fill(dome,with:.linearGradient(Gradient(colors:[.white,oat,honey]),startPoint:CGPoint(x:40,y:top-5),endPoint:CGPoint(x:40,y:top+11)))
                let count=Int((tiny ? 5:12)+level*(tiny ? 6:29))
                for i in 0..<count {
                    let x=14+Double(i*31%53)+2.5*sin(Double(i)*11.29)
                    let y=top+5+(82-top)*Double(i*17%43)/43+3.5*cos(Double(i)*7.31)
                    let r=(tiny ? 2.2:0.95)+Double(i*7%11)*0.1*(1+level*1.8)
                    bubble(&g,x,y,r)
                }
                for i in 0..<(tiny ? 7:15) {
                    let x=12+Double(i)*(tiny ? 9.3:4)
                    let y=top-3+pow((x-40)/15,2)
                    bubble(&g,x,y,1.5+level+Double(i*5%4)*0.55)
                }
            }
            box(9,25,5,56,3,[.white.opacity(0.88),.white.opacity(0.1)],true)
            box(67,30,2,47,1,[.white.opacity(0.65),.clear],true)
            box(17,94,46,2,1,[sage,.white,sage])
            box(1,66,78,tiny ? 10:6,2,[.red,coral,.red,.brown],true)
            box(7,12,66,6,3,glass)
            box(9,2,62,12,4,[honey,oat,honey,.brown],true)
            if !tiny {
                for i in 0..<18 {box(13+Double(i)*3,5,1,7,0.5,[.brown.opacity(0.5)])}
                for i in 0..<4 {box(53,33+Double(i)*8,i%2==0 ? 10:6,1.8,1,[.white.opacity(0.9)])}
            }
        }
    }
}
struct LivingJar:View {
    let face:Face
    let preview:Bool
    var tile:TileContext?=nil
    var popup:PopupContext?=nil
    @State private var shown=false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        Vessel(level:preview || shown || reduced || face.fallen || face.peaked ? face.rise:min(0,face.rise),fallen:face.fallen)
            .animation(reduced || preview || face.rise<0 ? nil:.easeInOut(duration:0.8),value:shown)
            .animation(reduced || face.rise<0 ? nil:.easeInOut(duration:0.8),value:face.rise)
            .overlay {
                if face.b.foaming(at:face.now) {
                    if reduced || preview { Foam(seconds:nil) }
                    else if let tile, tile.dockVisible {
                        DMAnimation(tile,fps:30){ seconds in Foam(seconds:seconds) }
                    } else if let popup {
                        DMAnimation(popup,fps:30){ seconds in Foam(seconds:seconds) }
                    } else {Foam(seconds:nil)}
                }
            }
            .task { await Task.yield(); shown=true }
            .accessibilityLabel("Starter jar")
    }
}
extension View {
    func minuteClock(_ tick:@escaping @MainActor @Sendable ()->Void,_ active:Bool,_ peak:Date?)->some View {
        task(id:active ? (peak ?? Date.distantFuture) : nil) { @MainActor in
            guard active else{return}
            while !Task.isCancelled {
                tick()
                let instant=Date()
                let minute=60-instant.timeIntervalSince1970.truncatingRemainder(dividingBy:60)
                let remaining=peak?.timeIntervalSince(instant) ?? 0
                let wait=remaining>0 ? min(remaining,minute):minute
                do {try await Task.sleep(for:.seconds(wait+0.01))} catch{return}
            }
        }
    }
}
struct JarTile:View {
    let c:TileContext
    @ObservedObject var j=Journal.shared
    @State var now=Date()
    var body:some View {
        let f=Face(j,c.isPreview,c.previewState,c.previewExample,now)
        let h=c.size.height
        let side=c.edge != .bottom
        let full=c.tier == .full
        let active = !f.b.feeds.isEmpty
        let ink=f.late || f.fallen ? coral:oat
        let jar=LivingJar(face:f,preview:c.isPreview,tile:c).id(!f.peaked && !f.fallen && !f.late && (c.isHovered || c.isPopupOpen))
        let title=Text("Starter Jar").font(.system(size:max(10,min(16,h*0.18)),weight:.bold,design:.serif)).foregroundStyle(sage)
        let finished=f.peaked || f.fallen
        let summary=finished ? (side && !full ? (f.fallen ? "Fell":"Peak"):f.result):f.value+(active && !side && full ? " since feed":"")
        let main=Text(summary).font(.system(size:finished ? (side ? max(10,h*0.18):max(11,min(28,h*0.28))) : active ? max(11,min(30,h*0.33)):min(17,h*0.29),weight:.bold,design:.rounded)).foregroundStyle(ink)
        let peak=Text(finished ? f.value+" since feed":f.peak).font(.system(size:side ? max(10,h*0.15):max(10,min(18,h*0.22)),weight:.semibold)).foregroundStyle(f.late ? coral:sage)
        Group {
            if side && full && finished {
                VStack(spacing:0){jar; main; peak}
            } else if side && full {
                VStack(spacing:1){
                    HStack(spacing:3){jar.frame(width:c.size.width*0.35); main}
                    if active {peak} else {title}
                }
            } else {
                HStack(spacing:side ? 1:5){
                    jar.frame(width:min(h*0.78,c.size.width*(side ? 0.34:0.34)))
                    VStack(alignment:.leading,spacing:0){
                        if full || (!active && !side && h>=36) {title}
                        if side && !active {
                            Text(f.state.isEmpty ? "Feed":f.state=="Loading" ? "Wait":"Error").font(.system(size:10,weight:.bold))
                        } else {main}
                        if finished && side {Text(f.value).font(.system(size:10,weight:.bold))}
                        else if active && !side && (h>=36 || finished) {peak}
                        else if active && f.late {Text("Late").font(.system(size:10,weight:.bold)).foregroundStyle(coral)}
                    }
                }
            }
        }.lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(oat)
        .padding(.vertical,h<40 ? 2:4).padding(.horizontal,side ? 1:5)
        .frame(width:c.size.width,height:h)
        .background(LinearGradient(colors:[c.isPressed ? .black:c.isHovered ? sage.opacity(0.35):.white.opacity(0.08),.clear],startPoint:.topLeading,endPoint:.bottomTrailing).background(f.late || f.fallen ? Color(red:0.26,green:0.09,blue:0.06):pine))
        .overlay(RoundedRectangle(cornerRadius:h*0.17).strokeBorder(c.isPopupOpen ? honey:sage.opacity(0.3),lineWidth:c.isPopupOpen ? 2:1))
        .clipShape(RoundedRectangle(cornerRadius:h*0.17))
        .minuteClock({now=Date()},!c.isPreview && c.dockVisible && active,f.b.due)
    }
}
