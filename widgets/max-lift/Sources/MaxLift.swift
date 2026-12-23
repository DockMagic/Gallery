import DockMagicKit
import SwiftUI

let ink=Color(red:0.13,green:0.16,blue:0.19)
let red=Color(red:0.65,green:0.12,blue:0.085)
let paper=Color(red:1,green:0.91,blue:0.69)
let gold=Color(red:1,green:0.68,blue:0.14)
func showFont(_ n:CGFloat)->Font { .system(size:n,weight:.black,design:.serif) }
struct Poster:View {
    var body:some View {
        ZStack {
            LinearGradient(colors:[paper,Color(red:0.97,green:0.79,blue:0.49)],startPoint:.top,endPoint:.bottom)
            Canvas { g,s in
                let mid=CGPoint(x:s.width*0.3,y:s.height*0.45)
                let r=s.width+s.height
                for i in 0..<24 {
                    var p=Path()
                    p.move(to:mid)
                    for a in [0.0,0.115] {
                        let t=Double(i)*Double.pi/12+a
                        p.addLine(to:CGPoint(x:mid.x+cos(t)*r,y:mid.y+sin(t)*r))
                    }
                    g.fill(p,with:.color(red.opacity(0.066)))
                }
                for i in 0..<Int(s.width*s.height/28){
                    let x=(sin(Double(i)*74.41)+1)*s.width/2
                    let y=(sin(Double(i)*17.27)+1)*s.height/2
                    g.fill(Path(CGRect(x:x,y:y,width:1,height:1)),with:.color(ink.opacity(0.09)))
                }
            }
        }
    }
}
struct Dome:Shape {
    func path(in rect:CGRect)->Path{
        var p=Path()
        p.move(to:.init(x:0,y:1))
        p.addCurve(to:.init(x:0.5,y:0),control1:.init(x:0.23,y:0.78),control2:.init(x:0.03,y:0))
        p.addCurve(to:.init(x:1,y:1),control1:.init(x:0.97,y:0),control2:.init(x:0.77,y:0.78))
        p.closeSubpath()
        return p.applying(.init(scaleX:rect.width,y:rect.height))
    }
}
struct Tower:View {
    let value:Double?
    let strike:Int
    let record:Bool
    var target:Double?=nil

    @Environment(\.accessibilityReduceMotion) var reduce
    var previewBurst=false
    @State var flash=false
    @State var flare=1.0
    @State var event=0
    @State var phase=0
    @State var angle=0.0
    var body:some View {
        let level=value.map{0.13+0.84*$0/($0+135)} ?? 0
        let hit=target ?? 0
        let position=phase==1 ? 0.0 : phase==2 ? 1.0 : phase==3 ? 0.13+0.84*hit/(hit+135) : level
        Rig(position:position,angle:angle,burst:record && (flash || previewBurst) && !reduce,flare:flare)
        .onChange(of: strike) { _,new in event=new }
        .task(id:event) {
            flash=false
            phase=0
            angle=0
            guard !reduce,target != nil,event>0 else{return}
            phase=1
            do {
                try await Task.sleep(for:.milliseconds(90))
                withAnimation(.easeOut(duration:0.33)){phase=record ? 2:3}
                if !record {
                    try await Task.sleep(for:.milliseconds(530))
                    withAnimation(.easeInOut(duration:0.26)){phase=0}
                } else {
                    try await Task.sleep(for:.milliseconds(330))
                    withAnimation(.easeInOut(duration:0.36)){phase=0}
                    flash=true
                    flare=0.54
                    for a in [26.0,-23,16,-10,0] {
                        withAnimation(.easeInOut(duration:0.105)){angle=a;flare=a>0 ? 1:0.72}
                        try await Task.sleep(for:.milliseconds(108))
                    }
                    flash=false
                }
            } catch {}
        }
    }
}
struct MaxLift:DockWidget {
    let id="max-lift",name="Max Lift",symbol="dumbbell.fill"
    var tileWidth:TileWidth{.extraWide}
    var tileChrome:TileChrome{.fullBleed}
    var handlesGlyphTier:Bool{true}
    let size=CGSize(width:490,height:610)
    var popupSizing:PopupSizing{PopupSizing(preferred:size,min:size,max:size)}
    var previewExamples:[String]{["Record"]}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    @MainActor func tile(_ c:TileContext)->some View { Face(c:c) }
    @MainActor func popup(_ c:PopupContext)->some View { Panel(c:c) }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var log:Log
    init(c:TileContext){
        self.c=c
        self._log=ObservedObject(wrappedValue:c.isPreview ? .demo:.shared)
    }
    var body:some View {
        let book=c.previewState == .empty ? Book():log.book
        let w=c.size.width,h=c.size.height
        let side=c.edge != .bottom
        let full=c.tier == .full
        let tiny=side && w<55
        let state=c.previewState == .failed || log.failed ? "Error" : log.loading || c.previewState == .loading ? "Loading" : book.best == nil ? (book.history.isEmpty ? "Log set":"Unreliable") : ""
        let best=state.isEmpty ? book.best:nil
        let change=book.change(log.today).map{"+\($0) kg"} ?? ""
        let title=book.lift.rawValue
        let width=side ? w*(tiny ? 0.29:0.36):h*0.74
        let win=best != nil && (log.record || c.previewExample=="Record")
        let active=c.isPopupOpen || c.isPressed
        HStack(spacing:0){
            Tower(value:best,strike:log.strike,record:win,target:log.target,previewBurst:c.previewExample=="Record").frame(width:width).padding(.vertical,tiny ? 2:3)
            VStack(spacing:0){
                if win {
                    PrintLine(text:tiny ? title+" • RECORD":full && !side ? "★  RECORD  ★":"RECORD",size:max(10,h*0.20),color:paper)
                        .padding(.vertical,full ? 1:0).background(red)
                    PrintLine(text:(tiny ? "":title+" ")+(best.map(kg) ?? ""),size:max(10.5,h*(side ? 0.22:0.29)),color:active ? paper:ink)
                    if full && !change.isEmpty {
                        PrintLine(text:change+(side ? " / 8 wk":" in 8 weeks"),size:max(10,h*0.16),color:active ? paper:ink)
                    }
                } else if tiny || side {
                    PrintLine(text:title,size:tiny ? 9.5:max(10,h*0.18),color:active ? gold:red)
                    PrintLine(text:best.map{kg($0).replacingOccurrences(of:" ",with:"")} ?? (state=="Log set" ? "Log":state),size:tiny ? max(10.5,h*0.36):max(13,h*0.255),color:active ? paper:ink)
                    if full && best != nil {
                        PrintLine(text:change.isEmpty ? "No trend":change+" / 8 wk",size:max(10,h*0.16),color:active ? paper:ink)
                    }
                } else {
                    PrintLine(text:full ? title.uppercased()+" • BEST":title,size:max(10,h*0.19),color:active ? gold:red)
                    PrintLine(text:best.map(kg) ?? state,size:best==nil ? min(16,max(10,h*0.21)):max(12,h*0.36),color:active ? paper:ink)
                    if full && best != nil {
                        PrintLine(text:change.isEmpty ? "Need 8 weeks":change+" in 8 weeks",size:max(10,h*0.17),color:active ? paper:ink)
                    }
                }
            }.frame(maxWidth:.infinity).padding(.trailing,tiny ? 2:5)
        }.tileValue(title+" "+(best.map(kg) ?? state)+(change.isEmpty ? "":", "+change+" in eight weeks")).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(active ? paper:ink)
        .frame(width:w,height:h).background{if active {ink} else {Poster()}}
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(c.isPressed ? .white:c.isHovered ? gold:active ? red:ink,lineWidth:c.isHovered || c.isPressed ? 3:1.5))
        .clipShape(RoundedRectangle(cornerRadius:6))
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in log.today=Date()}
    }
}

struct PrintLine:View {
    let text:String
    let size:CGFloat
    let color:Color
    var body:some View{
        Canvas {g,s in
            let font:Font = size<=12 ? .system(size:size,weight:.heavy).width(.condensed):showFont(size)
            let label=g.resolve(Text(text).font(font).foregroundColor(color))
            let measured=label.measure(in:CGSize(width:2000,height:200))
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:min(1,s.width/max(1,measured.width)),y:1)
            g.draw(label,at:.zero,anchor:.center)
        }.frame(height:size*1.55).frame(height:size*1.10).accessibilityLabel(text)
    }
}
