import SwiftUI

let ink = Color(red:0.12,green:0.19,blue:0.26)
let redInk = Color(red:0.75,green:0.19,blue:0.14)
let pine = Color(red:0.04,green:0.31,blue:0.24)
let paper = Color(red:1,green:0.972,blue:0.866)
let rule = Color(red:0.39,green:0.64,blue:0.74)
func script(_ size:CGFloat)->Font { .custom("Noteworthy-Bold",size:size) }

struct Baize:View {
    var body:some View {
        Canvas { g,s in
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[pine,pine.opacity(0.95),Color(red:0.01,green:0.16,blue:0.13)]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
            var fibers = Path()
            for i in 0..<Int(s.width*s.height/7) {
                let x = CGFloat(i*7919%10007)/10007*s.width
                let y = CGFloat(i*317%997)/997*s.height
                fibers.move(to:CGPoint(x:x,y:y))
                fibers.addLine(to:CGPoint(x:x+1,y:y+CGFloat(i%3-1)))
            }
            g.stroke(fibers,with:.color(.white.opacity(0.12)),lineWidth:0.6)
        }
    }
}
struct Sheet:View {
    var large = false
    var miniature = false
    var body:some View {
        GeometryReader { geo in
            let h = geo.size.height
            let band:CGFloat = miniature ? 1 : large ? 16 : min(h*0.12,9)
            let margin:CGFloat = miniature ? 1 : large ? 25 : 5
            ZStack(alignment:.top) {
                RoundedRectangle(cornerRadius:3).fill(Color(red:0.74,green:0.65,blue:0.48)).offset(y:large ? 4:1.5)
                RoundedRectangle(cornerRadius:3).fill(paper).offset(y:large ? 2:0.7)
                RoundedRectangle(cornerRadius:3).fill(LinearGradient(colors:[.white,paper,Color(red:0.96,green:0.90,blue:0.75)],startPoint:.topLeading,endPoint:.bottomTrailing))
                Canvas { g,s in
                    let step = large ? 32 : max(9,h/4)
                    for y in stride(from:band+step, to:h, by:step) {
                        g.fill(Path(CGRect(x:0,y:y,width:s.width,height:0.7)),with:.color(rule.opacity(large ? 0.32:0.22)))
                    }
                    for x in miniature ? [margin] : [margin,margin+(large ? 3:1.5)] {
                        g.fill(Path(CGRect(x:x,y:0,width:0.7,height:h)),with:.color(redInk.opacity(0.48)))
                    }
                }
                Rectangle().fill(LinearGradient(colors:[Color(white:0.38),ink,.black.opacity(0.9)],startPoint:.top,endPoint:.bottom)).frame(height:band)
                    .overlay {
                        HStack {
                            ForEach(0..<2) { i in
                                if i == 1 { Spacer() }
                                Capsule().fill(LinearGradient(colors:[.brown,.white,.gray],startPoint:.top,endPoint:.bottom)).frame(width:min(geo.size.width*0.15,24),height:min(3,band/3))
                            }
                        }.padding(.horizontal,geo.size.width*0.16)
                    }
            }
        }.shadow(color:.black.opacity(0.36),radius:large ? 5:1,x:1,y:large ? 5:2)
    }
}
struct Pencil:View {
    var length:CGFloat
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            func block(_ x:CGFloat,_ end:CGFloat,_ colors:[Color]) {
                g.fill(Path(CGRect(x:x*w,y:0,width:(end-x)*w,height:h)),with:.linearGradient(Gradient(colors:colors),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            }
            func tip(_ scale:CGFloat,_ color:Color) {
                var p = Path()
                p.move(to:CGPoint(x:0,y:h/2))
                p.addLine(to:CGPoint(x:w*0.21*scale,y:h*(1-scale)/2))
                p.addLine(to:CGPoint(x:w*0.21*scale,y:h*(1+scale)/2))
                p.closeSubpath()
                g.fill(p,with:.color(color))
            }
            tip(1,Color(red:1,green:0.8,blue:0.54))
            tip(0.36,ink)
            block(0.205,0.76,[.orange,.yellow,Color(red:1,green:0.67,blue:0.03),.brown])
            block(0.75,0.89,[.gray,.white,.gray,ink])
            block(0.79,0.81,[ink,.gray,ink])
            block(0.89,1,[.pink,Color(red:1,green:0.66,blue:0.59),redInk])
        }.frame(width:length,height:max(4,length*0.164)).shadow(color:.black.opacity(0.45),radius:1,y:1.5)
    }
}
struct TallyLayout {
    let count:Int
    var groups:Int { count > 0 ? 1+(count-1)/5 : 0 }
    func marks(_ group:Int)->Int {
        guard group >= 0 && group < groups else { return 0 }
        return min(5,count-group*5)
    }
    func columns(in size:CGSize)->Int {
        let ratio = max(1,size.width)/max(1,size.height)
        let rows = max(1,Int((sqrt(CGFloat(groups)*1.32/ratio)).rounded()))
        return groups == 0 ? 1 : 1+(groups-1)/rows
    }
}
struct Tally:View {
    let count:Int
    var available:CGFloat = 104
    var body:some View {
        let layout = TallyLayout(count:count)
        Canvas { g,s in
            let columns = layout.columns(in:s)
            let rows = max(1,1+(layout.groups-1)/columns)
            let cell = min(23,s.width/CGFloat(columns),s.height*1.32/CGFloat(rows))
            let height = cell/1.32
            let last = layout.marks(layout.groups-1)
            let unused = rows == 1 ? CGFloat(max(0,4-last))*cell*0.17 : 0
            let left = (s.width-CGFloat(columns)*cell+unused)/2
            let top = (s.height-CGFloat(rows)*height)/2
            for group in 0..<layout.groups {
                let x = left+CGFloat(group%columns)*cell
                let y = top+CGFloat(group/columns)*height
                var strokes = Path()
                let n = layout.marks(group)
                for i in 0..<min(4,n) {
                    let base = x+cell*(0.20+0.17*CGFloat(i))
                    strokes.move(to:CGPoint(x:base+cell*0.055,y:y+height*0.14))
                    strokes.addLine(to:CGPoint(x:base,y:y+height*0.86))
                }
                if n == 5 {
                    strokes.move(to:CGPoint(x:x+cell*0.10,y:y+height*0.78))
                    strokes.addLine(to:CGPoint(x:x+cell*0.88,y:y+height*0.22))
                }
                g.stroke(strokes,with:.color(ink),style:StrokeStyle(lineWidth:cell*0.09,lineCap:.round))
            }
        }.frame(width:min(available,CGFloat(layout.groups)*23),height:18)
         .accessibilityLabel("\(count) rounds")
    }
}
struct Loop:Shape {
    func path(in rect:CGRect)->Path {
        var p = Path()
        for i in 0...120 {
            let a = Double(i)*0.055-1.1
            if rect.height <= 26 {
                let dx = cos(a), dy = sin(a)
                let x = rect.midX + rect.width*0.47*copysign(pow(abs(dx),0.69),dx)
                let y = rect.midY + rect.height*(0.435*copysign(pow(abs(dy),0.69),dy)-0.025*dx+0.014*sin(3*a))
                if i == 0 { p.move(to:CGPoint(x:x,y:y)) } else { p.addLine(to:CGPoint(x:x,y:y)) }
                continue
            }
            let x = rect.midX + rect.width*0.46*cos(a)
            let y = rect.midY + rect.height*(0.39*sin(a)-0.055*cos(a)+0.018*sin(a*4)+Double(i)/1800-0.03)
            if i == 0 { p.move(to:CGPoint(x:x,y:y)) } else { p.addLine(to:CGPoint(x:x,y:y)) }
        }
        return p
    }
}
struct Written<Content:View>:View {
    let token:String
    let ring:Bool
    var start = false
    var pencil = false
    @ViewBuilder var content:()->Content
    @State private var progress:CGFloat = 1
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        content().modifier(PenStroke(progress:reduce ? 1:progress,ring:ring,pencil:pencil))
            .onAppear { if start { write() } }
            .onChange(of:token) { _,_ in write() }
    }
    func write() {
        guard !reduce else { progress = 1; return }
        progress = 0
        Task { @MainActor in
            await Task.yield()
            withAnimation(.linear(duration:0.76)) { progress = 1 }
        }
    }
}
struct PenStroke:AnimatableModifier {
    var progress:CGFloat
    let ring:Bool
    let pencil:Bool
    var animatableData:CGFloat {
        get { progress }
        set { progress = newValue }
    }
    func body(content:Content)->some View {
        let written = min(1,max(0,progress*2.5))
        return content.mask(alignment:.leading) {
            GeometryReader { s in Rectangle().frame(width:s.size.width*written) }
        }.overlay {
            if pencil && written > 0 && written < 1 {
                GeometryReader { geo in
                    Pencil(length:25).rotationEffect(.degrees(-48))
                        .position(x:geo.size.width*written+8,y:geo.size.height*0.42+4*sin(written*28))
                }.allowsHitTesting(false)
            }
            if ring {
                Loop().trim(from:0,to:max(0,(progress-0.4)/0.6))
                    .stroke(redInk,style:StrokeStyle(lineWidth:1.35,lineCap:.round))
            }
        }
    }
}
