import DockMagicKit
import SwiftUI

struct LightMail: DockWidget {
    let id="light-mail"
    let name="Light Mail"
    let symbol="envelope"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var previewExamples:[String]{["Outer planets","Reply"]}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var popupSizing:PopupSizing {
        let s=CGSize(width:548,height:650)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {MailTile(c:c)}
    func popup(_ c:PopupContext)->some View {Office(c:c)}
}

let ink=Color(red:0.06,green:0.16,blue:0.26)
let blue=Color(red:0.08,green:0.32,blue:0.52)
let red=Color(red:0.74,green:0.16,blue:0.14)
let paper=Color(red:1,green:0.954,blue:0.82)
let gold=Color(red:1,green:0.78,blue:0.37)

struct Stripes:View {
    var body:some View {
        Canvas {ctx,s in
            ctx.fill(Path(CGRect(origin:.zero,size:s)),with:.color(paper))
            let d=s.height*1.7
            guard d>0 else{return}
            for i in -1...Int(s.width/d) {
                let x=CGFloat(i)*d
                var p=Path()
                p.move(to:.init(x:x,y:s.height))
                p.addLine(to:.init(x:x+d*0.48,y:0))
                p.addLine(to:.init(x:x+d*1.16,y:0))
                p.addLine(to:.init(x:x+d*0.68,y:s.height))
                p.closeSubpath()
                ctx.fill(p,with:.color(i%2==0 ? red:blue))
            }
        }.clipped()
    }
}

struct Envelope:View {
    var body:some View {
        GeometryReader {g in
            let h=g.size.height
            let w=g.size.width
            ZStack {
                LinearGradient(colors:[paper,Color(red:0.83,green:0.63,blue:0.41)],startPoint:.top,endPoint:.bottom)
                Path {p in
                    p.move(to:.init(x:0,y:h))
                    p.addLine(to:.init(x:w/2,y:h*0.34))
                    p.addLine(to:.init(x:w,y:h))
                }.fill(paper)
                Path {p in
                    p.move(to:.zero)
                    p.addLine(to:.init(x:w/2,y:h*0.65))
                    p.addLine(to:.init(x:w,y:0))
                }.fill(.white).shadow(color:ink.opacity(0.85),radius:0.6,y:1.3)
                VStack(spacing:0){
                    Stripes().frame(height:max(2,h*0.16))
                    Spacer(minLength:0)
                    Stripes().frame(height:max(2,h*0.16))
                }
                Circle().fill(red.gradient).frame(width:h*0.25).offset(y:h*0.09)
            }.clipShape(RoundedRectangle(cornerRadius:h*0.1))
        }
    }
}

struct Globe:View {
    let name:String
    var body:some View {
        let c=Orbit.color(name)
        ZStack {
            Circle().fill(c)
            Canvas {ctx,s in
                let d=min(s.width,s.height)
                for i in 0..<4 {
                    let x=[0.14,0.5,0.21,0.62][i]*d
                    let y=[0.24,0.53,0.32,0.7][i]*d
                    let band=["Jupiter","Saturn","Neptune"].contains(name)
                    let box=CGRect(x:band ? 0:x,y:band ? Double(i)*d/4:y,width:band ? d:d*0.24,height:band ? d*0.12:d*0.18)
                    ctx.fill(Path(ellipseIn:box),with:.color(name=="Earth" ? .green : ink.opacity(0.3)))
                }
            }.clipShape(Circle())
            Circle().fill(LinearGradient(colors:[.white.opacity(0.65),.clear,ink.opacity(0.88)],startPoint:.topLeading,endPoint:.bottomTrailing))
            Circle().strokeBorder(.white.opacity(0.45),lineWidth:0.8)
            if name=="Saturn" {Ellipse().stroke(gold,lineWidth:1.6).scaleEffect(x:1.36,y:0.32).rotationEffect(.degrees(-23))}
        }.aspectRatio(1,contentMode:.fit)
    }
}

struct Route:View {
    let target:String
    let fraction:Double
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader {g in
            let h=min(g.size.height,g.size.width/4)
            let w=g.size.width
            let d=h*0.86
            let travel=max(0,w-3.3*h)
            ZStack {
                Path {p in
                    p.move(to:CGPoint(x:h*0.6,y:h/2))
                    p.addLine(to:CGPoint(x:w-h*0.6,y:h/2))
                }.stroke(paper.opacity(0.74),style:StrokeStyle(lineWidth:1.4,dash:[3,3]))
                Globe(name:"Earth").frame(width:d,height:d).position(x:h*0.5,y:h/2)
                Globe(name:target).frame(width:d,height:d).position(x:w-h*0.57,y:h/2)
                Envelope().frame(width:h*1.24,height:h*0.85).position(x:w/2+travel*(fraction-0.5),y:h/2)
                    .animation(reduce || target=="Moon" ? nil:.linear(duration:1),value:fraction)
            }.frame(width:w,height:h).position(x:w/2,y:g.size.height/2)
        }
    }
}

func status(_ preview:Bool,_ state:PreviewState?,_ live:String)->String {
    if preview {return state == .failed ? "Unavailable" : state == .loading ? "Loading" : ""}
    return live=="Reading" ? "Loading":live
}

struct MailTile:View {
    let c:TileContext
    @ObservedObject var post=Post.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let state=status(c.isPreview,c.previewState,post.state)
        let book=c.isPreview ? (c.previewState == .empty ? Ledger():(c.previewExample == "Outer planets" ? Ledger.outer:c.previewExample == "Reply" ? Ledger.returningSample:Ledger.sample)):post.book
        let active = book.inTransit(Date())
        return AtDeadline(next: { now in
            guard !c.isPreview, c.dockVisible, state.isEmpty else { return nil }
            let end = active.lazy.compactMap { $0.nextChange(after:now) }.min()
            return clockDeadline(end, now: now, reduced: reduce)
        }) { now in
            let list = active.filter { $0.answer > now }
            if let item = list.first, state.isEmpty {
                if reduce || c.isPreview || !c.dockVisible {
                    face(item,list.count,now,state)
                } else {
                    DMAnimation(c, fps: item.to == "Moon" ? 30 : 1) { _ in
                        face(item,list.count,Date(),state)
                    }
                }
            } else { face(nil,0,now,state) }
        }.task {if !c.isPreview {await post.load()}}
    }
    func face(_ letter:Letter?,_ count:Int,_ date:Date,_ state:String)->some View {
        let w=c.size.width,h=c.size.height
        let full=c.tier == .full
        let wide=w>h*2
        let tiny=w<64
        let reply=letter?.returning(date) ?? false
        let left=letter?.legLeft(date) ?? 0
        let glyph=w<44
        let label=letter?.to ?? (state.isEmpty ? "Light Mail":state)
        let title=label+(count>1 ? " +\(count-1)":"")
        let stripe=full ? 4.0:2.0
        let time=(!wide && h<42) && left>=60 ? "\(Int(ceil(left/60)))m" : duration(left)
        let long=time.count>7
        return ZStack {
            LinearGradient(colors:[c.isHovered ? blue:ink,Color(red:0.025,green:0.065,blue:0.15)],startPoint:.topLeading,endPoint:.bottomTrailing)
            if h>=35 {
                VStack {Stripes().frame(height:stripe);Spacer(minLength:0);Stripes().frame(height:stripe)}
            }
            if let letter {
                let f=CGFloat(letter.position(date))
                if wide && full {
                    VStack(spacing:h*0.055){
                        HStack(spacing:3){
                            Text(reply ? title+" reply" : (long || count>1 ? title:"To "+title)).font(.system(size:h*(reply ? 0.202:0.235),weight:.bold,design:.serif)).foregroundStyle(gold)
                            Spacer(minLength:0)
                            Text(reply || long || count>1 ? time:time+" left").font(.system(size:h*(long ? 0.225:0.27),weight:.bold)).monospacedDigit()
                        }.minimumScaleFactor(0.65)
                        Route(target:letter.to,fraction:f).frame(height:h*0.35)
                    }.padding(.horizontal,h*0.14)
                } else if h<42 {
                    if wide {
                        HStack(spacing:2){
                            ZStack {
                                Rectangle().fill(paper.opacity(0.45)).frame(height:1)
                                Envelope().frame(width:16,height:11).offset(x:(f-0.5)*(w*0.36-17))
                                    .animation(reduce || letter.to=="Moon" ? nil:.linear(duration:1),value:f)
                            }.frame(width:w*0.36)
                            VStack(spacing:0){
                                Text(reply ? "↩ "+title:title).font(.system(size:11,weight:.bold)).foregroundStyle(gold)
                                Text(time).font(.system(size:13,weight:.heavy)).monospacedDigit()
                            }.minimumScaleFactor(0.58)
                        }.padding(.horizontal,3)
                    } else {
                        VStack(spacing:glyph ? -2:0){
                            Text(title).font(.system(size:glyph ? 10:11,weight:.bold)).foregroundStyle(gold)
                            HStack(spacing:1){
                                Image(systemName:reply ? "arrowshape.turn.up.left.fill":"envelope.fill").font(.system(size:glyph ? 8:11)).foregroundStyle(paper)
                                Text(time).font(.system(size:glyph ? 11:13,weight:.heavy)).monospacedDigit().minimumScaleFactor(0.68)
                            }
                        }.padding(.horizontal,1).padding(.bottom,2).minimumScaleFactor(0.6)
                        Stripes().frame(height:2).frame(maxHeight:.infinity,alignment:.bottom)
                        Capsule().fill(gold).frame(width:8,height:2).offset(x:(f-0.5)*(w-10)).frame(maxHeight:.infinity,alignment:.bottom)
                    }
                } else {
                    VStack(spacing:0){
                        Text(reply ? title+" reply":title).font(.system(size:h*0.195,weight:.bold)).foregroundStyle(gold)
                        Text(time).font(.system(size:h*(long ? 0.195:0.25),weight:.heavy)).monospacedDigit()
                        Route(target:letter.to,fraction:f).frame(height:h*0.25)
                    }.padding(.horizontal,4).minimumScaleFactor(0.66)
                }
            } else {
                let layout=wide ? AnyLayout(HStackLayout(spacing:5)):AnyLayout(VStackLayout(spacing:0))
                layout {
                    Envelope().frame(width:wide ? h*0.69:min(w*0.38,h*0.53),height:wide ? h*0.48:min(w*0.245,h*0.35))
                    VStack(alignment:wide ? .leading:.center,spacing:0){
                        Text(label).font(.system(size:state.isEmpty && full ? h*0.23:11,weight:.heavy,design:.serif))
                        if state.isEmpty && full {Text("Write a letter").font(.system(size:h*0.175,weight:.medium)).foregroundStyle(gold)}
                    }
                }.padding(.horizontal,tiny ? 1:5).minimumScaleFactor(0.56)
            }
        }.foregroundStyle(paper).lineLimit(1).minimumScaleFactor(0.72)
        .frame(width:w,height:h).clipShape(RoundedRectangle(cornerRadius:h*0.14))
        .overlay(RoundedRectangle(cornerRadius:h*0.14).strokeBorder(c.isPopupOpen ? gold : c.isHovered ? .white:.clear,lineWidth:2))
        .scaleEffect(c.isPressed ? 0.93:1)
        .tileValue(letter == nil ? label:(reply ? "Reply from ":"Mail to ")+"\(title), \(duration(left)) left")
    }
}
