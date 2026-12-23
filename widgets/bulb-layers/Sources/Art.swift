import SwiftUI

extension Color {
    init(_ hex:Int) { self.init(red:Double(hex>>16)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255) }
}
let pine = Color(0x123d39), paper = Color(0xffefd3), mint = Color(0xb5d5ba), gold = Color(0xffbd78)
extension Bulb {
    var tint:Color {
        switch self {
        case .snowdrop: paper
        case .crocus: Color(0xd59aff)
        case .daffodil: Color(0xffde55)
        case .hyacinth: Color(0xaaaaff)
        case .tulip: Color(0xff7667)
        }
    }
}
struct Brush {
    var g:GraphicsContext
    func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color,_ angle:Double = 0) {
        var c = g
        c.translateBy(x:x,y:y)
        c.rotate(by:.degrees(angle))
        c.fill(Path(ellipseIn:CGRect(x:-w/2,y:-h/2,width:w,height:h)),with:.color(color))
    }
    func poly(_ points:[CGPoint],_ colors:[Color]) {
        var p = Path()
        p.addLines(points)
        p.closeSubpath()
        let r = p.boundingRect
        g.fill(p,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:r.minX,y:0),endPoint:CGPoint(x:r.maxX,y:0)))
    }
    func stroke(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ bend:Double,_ color:Color,_ width:Double) {
        var p = Path()
        p.move(to:CGPoint(x:x,y:y))
        p.addQuadCurve(to:CGPoint(x:a,y:b),control:CGPoint(x:(x+a)/2+bend,y:(y+b)/2))
        g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
    }
    func bulb(_ x:Double,_ y:Double,_ r:Double,_ b:Bulb) {
        for i in -2...2 {
            let d = Double(i)
            stroke(x+d*2,y+r*0.55,x+d*5,y+r+7-abs(d),d*2,Color(0xd9a574),1.3)
        }
        let tan = Color(0xc87a45)
        poly([CGPoint(x:x-r*0.85,y:y),CGPoint(x:x+2,y:y-r*1.55),CGPoint(x:x+r*0.85,y:y)],[tan,paper,tan])
        oval(x,y,r*2,r*1.7,tan)
        oval(x-r*0.13,y-1,r*1.5,r*1.58,gold)
        oval(x-r*0.26,y-2,r*0.65,r*1.28,paper,12)
        oval(x+r*0.52,y,r*0.48,r*1.22,b.tint,-10)
    }
    func flower(_ b:Bulb,_ x:Double,_ y:Double,_ bloom:Double) {
        let t = b.tint
        switch b {
        case .daffodil:
            for i in 0..<6 {
                let a = Double(i)*60
                oval(x+sin(a * .pi/180)*9*bloom,y-cos(a * .pi/180)*9*bloom,12*bloom+2,18,t,a)
            }
            oval(x,y,16*bloom,16*bloom,Color(0xff952a))
            oval(x,y,8*bloom,8*bloom,Color(0xc45621))
        case .hyacinth:
            for i in 0..<12 {
                oval(x+Double(i%3-1)*8*bloom,y+Double(i/3)*8-12,4+9*bloom,12,i%2==0 ? t : Color(0x8172df))
            }
        case .snowdrop:
            stroke(x,y,x+13,y+5,10,mint,2)
            for i in -1...1 { oval(x+13+Double(i)*6*bloom,y+12,7,17,paper,-Double(i)*32*bloom) }
        default:
            let w = b == .tulip ? 1.0 : 0.75
            for i in [-1,1,0] {
                oval(x+Double(i)*9*w*bloom,y,6+12*w*bloom,29*w,i==0 ? t : t.opacity(0.82),Double(i)*32*bloom)
            }
            oval(x-3,y,3*bloom,16*w,paper.opacity(0.55),-8)
        }
    }
}
struct Pot:View,Animatable {
    let plan:Plan
    var time:Double
    var target:Int? = nil
    var animatableData:Double {
        get { time }
        set { time = newValue }
    }
    var body:some View {
        Canvas { context,size in
            let s = min(size.width/300,size.height/330)
            context.translateBy(x:(size.width-300*s)/2,y:(size.height-330*s)/2)
            if size.height < 200 && plan.open(Int(time.rounded())).isEmpty && time.rounded() == time && (time > 5 || plan.bulbs.isEmpty) { context.translateBy(x:0,y:-48*s) }
            context.scaleBy(x:s,y:s)
            let p = Brush(g:context)
            func pt(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
            let clay = [Color(0xb34c31),Color(0xffab70),Color(0xe57848),Color(0x9e402c)]
            p.oval(150,316,224,20,.black.opacity(0.25))
            p.poly([pt(16,128),pt(284,128),pt(246,319),pt(54,319)],clay)
            p.poly([pt(3,114),pt(297,114),pt(294,152),pt(6,152)],clay)
            p.oval(150,116,294,28,Color(0xffb07a))
            p.oval(150,117,266,19,Color(0x613c32))
            for i in 0..<3 {
                let d = Double(i), y = 122+d*61, a = 31+d*11
                let soil = [0x734633,0x55332b,0x3c2523][i]
                p.poly([pt(a,y),pt(300-a,y),pt(289-a,y+61),pt(a+11,y+61)],[Color(soil),Color(soil)])
                for k in 0..<42 {
                    let x = a+12+Double(k*97%211)/211*(276-2*a)
                    p.oval(x,y+Double(k*37%56)+2,Double(k%6+2),3,k%2==0 ? gold.opacity(0.26) : .black.opacity(0.22),Double(k*18))
                }
                if target == i { p.stroke(a+6,y+30,294-a,y+30,0,gold.opacity(0.32),49) }
            }
            for i in (0...2).reversed() {
                let row = plan.row(i)
                if row.isEmpty { continue }
                let n = [6,4,3][i]
                for k in 0..<n {
                    let b = row[k%row.count]
                    let x = 150+(Double(k)-Double(n-1)/2)*[34.0,46,54][i]
                    let base = 157+Double(i)*60
                    let start = Double(b.season.lowerBound), end = Double(b.season.upperBound)
                    let rise = min(1,max(0,time-start+1))
                    let fade = min(1,max(0,end+1-time))
                    let h = [42.0,76,95][i]+Double(k%2)*10
                    let tip = 122-h*rise*fade
                    let tx = x+Double(k%2==0 ? -1 : 1)*9
                    if rise*fade > 0 {
                        p.stroke(x,base,tx,122,7,mint.opacity(0.34),2)
                        p.stroke(tx,122,tx,tip,5,Color(0x8dc76c),s<0.4 ? 7 : 3)
                        for side in [-1.0,1] {
                            p.oval(tx+side*9,122-(122-tip)*0.26,10,(122-tip)*0.62,side<0 ? Color(0x579b59) : Color(0xa8cf63),side*30)
                        }
                        let open = max(0,min(rise,fade)*2-1)
                        if open>0 { p.flower(b,tx,tip,open) }
                    }
                    p.bulb(x,base,Double(10+i*4),b)
                }
            }
        }
    }
}

struct MiniPot:View,Animatable {
    var plan:Plan
    var time:Double
    var animatableData:Double {
        get { time }
        set { time = newValue }
    }
    var body:some View {
        Canvas { ctx,size in
            let scale = min(size.width/22,size.height/12)
            ctx.translateBy(x:size.width/2-11*scale,y:0)
            ctx.scaleBy(x:scale,y:scale)
            let p = Brush(g:ctx)
            p.poly([CGPoint(x:2,y:5),CGPoint(x:20,y:5),CGPoint(x:18,y:12),CGPoint(x:4,y:12)],[Color(0xe07744),gold,Color(0xd25d39)])
            p.stroke(1,5,21,5,0,gold,2)
            p.stroke(6,8,16,8,0,Color(0x61372c),4)
            for i in 0..<3 {
                let x = 6+Double(i)*5
                if !plan.row(i).isEmpty { p.oval(x,8,2,2,paper) }
                let list = plan.open(Int(time.rounded()))
                if !list.isEmpty {
                    let b = list[i%list.count]
                    let t = min(1,Double(b.season.upperBound+1)-time,time-Double(b.season.lowerBound)+1)
                    p.stroke(x,5,x,5-3.5*t,0,mint,1.3)
                    p.oval(x,5-3.5*t,3.6*t,3*t,b.tint)
                }
            }
        }
    }
}
