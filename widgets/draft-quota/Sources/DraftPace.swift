import DockMagicKit
import SwiftUI

struct DraftPace: DockWidget {
    let id = "draft-pace", name = "Draft Pace", symbol = "doc.on.doc"
    var tileWidth:TileWidth {.extraWide}
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Journal","Chapters","Plan","Calendar"]}
    var popupSizing:PopupSizing {
        let s = CGSize(width:480,height:540)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Desk(c:c)}
}
let ink = Color(red:0.065,green:0.18,blue:0.18)
let enamel = Color(red:0.14,green:0.39,blue:0.37)
let paper = Color(red:1,green:0.953,blue:0.83)
let brass = Color(red:0.93,green:0.69,blue:0.34)
let red = Color(red:0.67,green:0.17,blue:0.11)
func type(_ size:CGFloat)->Font {.custom("AmericanTypewriter",size:size)}
func phase(_ p:PreviewState?,_ preview:Bool,_ shelf:String)->String {
    if !preview{return shelf}
    switch p {case .loading:return "Loading";case .failed:return "Read error";default:return ""}
}
struct BoxArt:View {
    let fraction:Double
    let count:Int
    let event:UUID
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var flight:UUID?
    var body:some View {
        GeometryReader {g in
            let w = g.size.width,h = g.size.height
            let lift = min(1,fraction)*h*0.42
            let top = h*0.47-lift*(flight == nil ? 1:0.56)
            ZStack(alignment:.topLeading){
                RoundedRectangle(cornerRadius:w*0.065).fill(ink).overlay(RoundedRectangle(cornerRadius:w*0.065).strokeBorder(enamel,lineWidth:w*0.04)).frame(height:h*0.65).offset(y:h*0.28)
                if count>0 {
                    Rectangle().fill(LinearGradient(colors:[paper,brass],startPoint:.top,endPoint:.bottom)).frame(width:w*0.82,height:h*0.68-top).offset(x:w*0.09,y:top+h*0.12)
                    Canvas {ctx,s in
                        for i in stride(from:h*0.69,through:top+h*0.26,by:-max(2,h*0.035)){
                            ctx.fill(Path(CGRect(x:w*0.09,y:i,width:w*0.82,height:1)),with:.color(ink.opacity(0.45)))
                        }
                    }
                    ManuscriptSheet(w:w,h:h,ribbon:true).offset(x:w*0.09,y:top)
                    if let flight, !reduced {
                        ForEach(0..<3,id:\.self){i in
                            LoosePage(index:i,w:w,h:h,top:top)
                        }.id(flight).transition(.identity)
                    }
                }
                RoundedRectangle(cornerRadius:w*0.045).fill(LinearGradient(colors:[enamel,ink],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:w*0.045).strokeBorder(brass.opacity(0.65),lineWidth:1))
                    .frame(height:h*0.31).offset(y:h*0.68)
                HStack {
                    ForEach(0..<2,id:\.self){i in
                        if i==1 {Spacer()}
                        Circle().fill(LinearGradient(colors:[paper,brass,.brown],startPoint:.topLeading,endPoint:.bottomTrailing)).frame(width:w*0.05,height:w*0.05).shadow(radius:1,y:1)
                    }
                }.padding(.horizontal,w*0.08).offset(y:h*0.835-w*0.025)
                RoundedRectangle(cornerRadius:2).fill(LinearGradient(colors:[paper,brass,.brown],startPoint:.top,endPoint:.bottom))
                    .overlay(Rectangle().fill(ink).padding(.horizontal,w*0.05).padding(.vertical,h*0.044))
                    .shadow(color:.black.opacity(0.5),radius:1,y:1)
                    .frame(width:w*0.43,height:h*0.16).offset(x:w*0.285,y:h*0.75)
            }
            .animation(reduced ? nil:.easeOut(duration:0.23),value:flight)
            .animation(reduced ? nil:.easeOut(duration:0.42),value:fraction)
            .onChange(of:event){_,new in
                flight = reduced || count==0 ? nil:new
            }
            .task(id:flight){
                guard flight != nil else{return}
                try? await Task.sleep(for:.milliseconds(960))
                if !Task.isCancelled {flight=nil}
            }
        }.aspectRatio(1.24,contentMode:.fit)
    }
}
struct ManuscriptSheet:View {
    let w,h:CGFloat
    let ribbon:Bool
    var body:some View {
        ZStack {
            Rectangle().fill(paper).overlay(Rectangle().strokeBorder(Color.brown.opacity(0.6),lineWidth:0.8)).shadow(color:ink.opacity(0.6),radius:0,y:1)
            VStack(alignment:.leading,spacing:h*0.025){
                ForEach([0.41,0.62,0.51],id:\.self){v in
                    HStack(spacing:w*0.025){
                        Rectangle().fill(ink).frame(width:w*v*0.43)
                        Rectangle().fill(ink).frame(width:w*v*0.52)
                    }.frame(height:max(1,h*0.022))
                }
            }
            if ribbon {Rectangle().fill(red).frame(width:w*0.075,height:h*0.34).offset(x:w*0.31,y:h*0.04)}
        }.frame(width:w*0.82,height:h*0.26)
    }
}
struct LoosePage:View {
    let index:Int
    let w,h,top:CGFloat
    @State private var stage = 0
    var body:some View {
        let sign:CGFloat = index==1 ? -1:1
        let tilt = stage==1 ? sign * CGFloat(9+index) : stage==2 ? -sign*2 : 0
        let y = stage==1 ? h*0.095 : top + (stage==2 ? h*0.047:0)
        ManuscriptSheet(w:w,h:h,ribbon:index==2)
            .scaleEffect(stage==1 ? 0.78:1)
            .rotationEffect(.degrees(Double(tilt)))
            .offset(x:w*(0.09+(stage==1 ? sign*0.105:0)),y:y)
            .opacity(stage==0 ? 0:1)
            .task {
                do {
                    try await Task.sleep(for:.milliseconds(20+index*180))
                    stage=1
                    try await Task.sleep(for:.milliseconds(35))
                    withAnimation(.easeIn(duration:0.36)){stage=2}
                    try await Task.sleep(for:.milliseconds(360))
                    withAnimation(.easeOut(duration:0.15)){stage=3}
                } catch {}
            }
    }
}

struct PaceLabel {
    let title,detail,first,second:String
    var numeric = false
    init(_ title:String,_ detail:String,_ first:String,_ second:String,numeric:Bool=false){
        self.title=title
        self.detail=detail
        self.first=first
        self.second=second
        self.numeric=numeric
    }
    static func make(_ book:Book?,day:Int,face:String)->Self {
        switch face {
        case "Loading":return Self("Loading","","Loading","")
        case "Read error":return Self("Can’t load","","Can’t","load")
        case "":break
        default:return Self("Can’t save","","Can’t","save")
        }
        guard let b=book else{return Self("Set up draft","","Set up","draft")}
        let total=b.total(day)
        let delta=b.delta(day)
        let shortfall=short(max(0,b.goal-total))+" short"
        switch b.status(day) {
        case "Done":return Self("Book done",short(total)+" words","Book","done")
        case "Met":return Self("Done today","+"+short(delta)+" words","Done","today")
        case "Rest":return Self("Rest day",short(total)+" words","Rest","day")
        case "Reset":return Self("No days left",shortfall,"No days","left")
        case "Late":return Self("Deadline passed",shortfall,"Past","due")
        case "Wait":return Self("Starts "+stamp(b.start,"MMM d"),"","Before","start")
        default:
            let count=short(b.needed(day))
            let unit=b.needed(day)==1 ? "word":"words"
            return Self(count,unit+" left today",count,unit,numeric:true)
        }
    }
}

struct Face:View {
    let c:TileContext
    @ObservedObject var shelf = Shelf.shared
    var body:some View {
        let d=shelf.day
        let b=c.isPreview ? (c.previewState == .empty ? nil:Book.example(d)) : shelf.state.book
        let f=phase(c.previewState,c.isPreview,shelf.face)
        let label=PaceLabel.make(b,day:d,face:f)
        let active=f.isEmpty ? b:nil
        let amount=active?.total(d) ?? 0
        PaceCard(label:label,n:amount,goal:active?.goal ?? 1,event:shelf.logEvent,size:c.size,wide:c.edge == .bottom)
            .overlay(RoundedRectangle(cornerRadius:min(11,c.size.height/5)).strokeBorder(c.isPressed ? ink:c.isHovered ? red:c.isPopupOpen ? enamel:brass,lineWidth:c.isPressed ? 2.5:c.isHovered || c.isPopupOpen ? 2:1))
            .tileValue(label.title+" "+label.detail)
    }
}

struct PaceCard:View {
    let label:PaceLabel
    let n,goal:Int
    let event:UUID
    let size:CGSize
    let wide:Bool
    var body:some View {
        let w=size.width,h=size.height
        let art=BoxArt(fraction:Double(n)/Double(goal),count:n,event:event)
        let small=w<135 && wide || !wide && h<50
        let split=small && !label.numeric
        let title=split ? label.first:label.title
        let detail=small ? label.second:(!wide && w<80 && label.numeric ? label.second+" left":label.detail)
        ZStack {
            RoundedRectangle(cornerRadius:min(11,h/5)).fill(LinearGradient(colors:[paper,Color(red:0.93,green:0.82,blue:0.63)],startPoint:.top,endPoint:.bottom))
            if wide {
                HStack(spacing:3){
                    art.frame(width:w*0.39)
                    VStack(spacing:0){
                        if h>=54 {Text("DRAFT PACE").font(.system(size:11,weight:.bold,design:.monospaced)).foregroundStyle(red)}
                        if label.numeric {
                            Text(title).font(type(min(h*0.42,w*0.16)).bold()).minimumScaleFactor(0.62)
                        } else {
                            Text(title).font(.system(size:min(label.detail.isEmpty ? 15:21,h*0.36),weight:.heavy)).fontWidth(.condensed).minimumScaleFactor(0.53)
                        }
                        if !detail.isEmpty {
                            Text(detail).font(.system(size:max(10,min(14,h*0.20)),weight:.semibold)).minimumScaleFactor(0.83)
                        }
                    }.frame(maxWidth:.infinity)
                }.padding(.horizontal,4)
            } else if h<29 {
                VStack(spacing:-2){
                    Text(title).font(.system(size:11,weight:.heavy)).fontWidth(label.numeric ? .condensed:.compressed).minimumScaleFactor(0.83)
                    if !detail.isEmpty {Text(detail).font(.system(size:10,weight:.bold)).fontWidth(.condensed)}
                }.padding(.horizontal,2).frame(width:w,height:h)
            } else {
                VStack(spacing:0){
                    if h>=50 {art.frame(height:h*0.39)}
                    if label.numeric {
                        Text(title).font(type(min(h*0.41,w*0.32,h<62 ? 16:21)).bold()).minimumScaleFactor(0.65)
                    } else {
                        Text(title).font(.system(size:h<62 ? 12:15,weight:.heavy)).fontWidth(.compressed).minimumScaleFactor(0.66)
                    }
                    HStack(spacing:1){
                        if h<50 {art.frame(width:w*0.25)}
                        if !detail.isEmpty {
                            Text(detail).font(.system(size:10,weight:.bold)).fontWidth(.condensed).minimumScaleFactor(0.88)
                        }
                    }
                }.padding(.horizontal,2)
            }
        }.frame(width:w,height:h).foregroundStyle(ink).lineLimit(1)
    }
}
