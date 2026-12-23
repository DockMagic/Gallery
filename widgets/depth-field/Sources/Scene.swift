import SwiftUI

let paper = Color(red:0.028,green:0.155,blue:0.34)
let ice = Color(red:0.68,green:0.86,blue:1)
let mint = Color(red:0.32,green:1,blue:0.85)
let gold = Color(red:1,green:0.81,blue:0.36)

struct GridPaper: View {
    var body: some View {
        Canvas { g,s in
            for i in 0...Int(max(s.width,s.height)/12) {
                let a = CGFloat(i*12)
                var p = Path()
                p.move(to:.init(x:a,y:0)); p.addLine(to:.init(x:a,y:s.height))
                p.move(to:.init(x:0,y:a)); p.addLine(to:.init(x:s.width,y:a))
                g.stroke(p,with:.color(ice.opacity(i%5 == 0 ? 0.17 : 0.073)),lineWidth:0.7)
            }
        }.background(LinearGradient(colors:[Color(red:0.04,green:0.26,blue:0.53),paper],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}
enum Scale {
    static func position(_ d:Double)->Double {
        guard d.isFinite else { return 1 }
        let l = log10(max(0.01,d))
        return min(0.98,l < -1 ? (l+2)*0.08 : l <= 1 ? 0.08+(l+1)*0.26 : 0.6+(l-1)*0.095)
    }
    static func distance(_ p:Double)->Double {
        let x = min(0.98,max(0,p))
        return pow(10,x < 0.08 ? x/0.08-2 : x <= 0.6 ? (x-0.08)/0.26-1 : (x-0.6)/0.095+1)
    }
}
struct Drawing: View {
    let part:Int
    var body: some View {
        Canvas { g,s in
            let k = min(s.width,s.height)/100
            g.translateBy(x:(s.width-100*k)/2,y:s.height-100*k)
            g.scaleBy(x:k,y:k)
            func pen(_ xy:[Double], _ w:Double = 1.6, _ fill:Bool = false) {
                var p = Path()
                for i in stride(from:0,to:xy.count-1,by:2) {
                    let pt = CGPoint(x:xy[i],y:xy[i+1])
                    if i == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
                }
                if fill { g.fill(p,with:.color(ice.opacity(0.14))) }
                g.stroke(p,with:.color(.white),style:StrokeStyle(lineWidth:max(w,0.85/k),lineJoin:.round))
            }
            switch part {
            case 0:
                pen([11,45,11,15,22,15,26,8,42,8,46,15,54,15,54,45,11,45],2.4,true)
                pen([54,20,77,20,89,15,89,45,77,40,54,40],2.3,true)
                for i in [59.0,63,67,77] { pen([i,20,i,40]) }
                pen([11,22,54,22]); pen([23,45,23,51,43,51,43,45])
                pen([6,100,30,51,36,51,60,100],3); pen([33,51,33,100],3)
                pen([19,76,47,76]); pen([18,29,30,29,30,38,18,38,18,29])
            case 1:
                pen([45,17,42,11,43,5,49,2,56,4,58,10,56,17,52,20,55,23,62,26,65,48,62,59,59,59,59,39,57,51,61,96,65,99,55,99,50,62,43,95,46,99,35,99,41,52,40,37,36,56,32,55,36,28,46,22,45,17],2,true)
                pen([41,50,57,50]); pen([41,26,50,32,58,25]); pen([43,10,57,8])
            default:
                pen([0,99,24,54,31,59,51,16,61,36,66,35,80,70,87,63,100,99,0,99],1.6,true)
                pen([13,75,24,54,21,72,31,59,37,68,51,16,56,49,61,36,64,55,66,35])
                pen([34,53,41,49,44,54,51,43,57,53,62,47,68,56,73,53])
                pen([8,99,37,68,45,76,56,49,69,82,80,70,91,99])
                for i in 0..<6 {
                    let a = Double(i)*4
                    pen([23+a,98,39+a*0.4,80+a*0.6],0.8)
                    pen([53+a,98,58+a*0.45,70+a],0.8)
                }
            }
        }
    }
}
struct Scene: View {
    let limits:Limits?
    let mini:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    func blur(_ d:Double)->Double {
        guard let l = limits, !mini else { return 0 }
        return min(2.7,max(0, log10(l.near/d),log10(d/l.far))*6)
    }
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let start = mini ? w*0.28 : 68.0
            let span = w-start-(mini ? 1 : 16)
            let base = h-(mini ? 1 : 34)
            let x = { (d:Double) in start+Scale.position(d)*span }
            ZStack(alignment:.topLeading) {
                if let l = limits {
                    Rectangle().fill(mint.opacity(0.23))
                        .overlay(HStack(spacing:0) { mint.frame(width:1); Spacer(minLength:0); mint.frame(width:1) })
                        .frame(width:max(2,x(l.far)-x(l.near)),height:base).offset(x:x(l.near))
                }
                Drawing(part:0).frame(width:start,height:base*0.89).offset(y:base*0.11)
                Drawing(part:1).frame(width:base*0.73,height:base*0.73)
                    .opacity(blur(3)>0 ? 0.5 : 1).blur(radius:blur(3)).offset(x:x(3)-base*0.365,y:base*0.27)
                let peak = min(base*1.13,w*0.31)
                Drawing(part:2).frame(width:peak,height:base).opacity(blur(1000)>0 ? 0.5 : 1).blur(radius:blur(1000)).offset(x:x(1000)-peak/2)
                ice.frame(width:w,height:1).offset(y:base-1)
                if !mini {
                    ForEach([0.1,1,3,10,100,1000,Double.infinity],id:\.self) { d in
                        VStack(spacing:4) {
                            ice.frame(width:1,height:7)
                            Text(metres(d)).font(.system(size:11,weight:.medium,design:.monospaced))
                        }.frame(width:48).offset(x:x(d)-24,y:base)
                    }
                    if let l = limits {
                        gold.frame(width:1.5,height:base*0.24).offset(x:x(l.focus)-0.75)
                        Image(systemName:"arrowtriangle.down.fill").foregroundStyle(gold).offset(x:x(l.focus)-7)
                        Circle().fill(gold).stroke(paper,lineWidth:2).frame(width:12,height:12).offset(x:x(l.focus)-6,y:base-6)
                    }
                }
            }.animation(reduce ? nil : .easeOut(duration:0.13),value:limits?.range)
        }
    }
}
