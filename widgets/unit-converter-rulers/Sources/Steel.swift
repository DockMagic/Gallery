import SwiftUI

let ink = Color(red:0.075,green:0.12,blue:0.17)
let signal = Color(red:0.92,green:0.075,blue:0.11)
struct Steel: View {
    var body: some View {
        LinearGradient(colors:[.white,Color(white:0.75),Color(white:0.93),Color(white:0.81),Color(white:0.66)],startPoint:.top,endPoint:.bottom)
            .overlay {
                Canvas { ctx, size in
                    for i in 0..<Int(size.height * 2) {
                        let x = CGFloat((i * 79) % 137) / 137 * size.width
                        let rect = CGRect(x:x-size.width*0.45,y:CGFloat(i)/2,width:size.width*0.9,height:0.5)
                        ctx.fill(Path(rect),with:.color(i%3 == 0 ? ink.opacity(0.09) : .white.opacity(0.17)))
                    }
                }
            }
            .overlay(LinearGradient(colors:[ink.opacity(0.14),.white.opacity(0.25),.clear,ink.opacity(0.09),.white.opacity(0.22),.clear],startPoint:.leading,endPoint:.trailing))
    }
}

func interval(_ target: Double) -> Double {
    let base = pow(10,floor(log10(target)))
    return base * ([1.0,2,5,10].first { $0 * base >= target } ?? 10)
}
func dragValue(_ x: Double, _ distance: Double, _ step: Double) -> Double {
    x - (distance / 72 * 100).rounded() * step / 100
}

struct Scales: View {
    @ObservedObject var model: Instrument
    let reading: Reading
    @State private var resting: (Reading,Double)?
    @State private var start: (Double,Double)?
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let pair = reading.pair
        let x = parseValue(reading.raw) ?? 0
        let step = start?.1 ?? (resting?.0 == reading ? resting?.1 : nil) ?? interval(max(1,abs(x)/6))
        ZStack {
            VStack(spacing:6) {
                tape(x,step,true)
                tape(pair.convert(x),step * pair.ratio,false)
            }
            ZStack {
                RoundedRectangle(cornerRadius:4)
                    .fill(LinearGradient(colors:[.white.opacity(0.65),.clear,.white.opacity(0.34),.clear,.white.opacity(0.55)],startPoint:.leading,endPoint:.trailing))
                    .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(.white.opacity(0.85)))
                    .shadow(color:.black.opacity(0.4),radius:2,y:1)
                Rectangle().fill(signal).frame(width:1.5)
                Canvas { ctx,size in
                    for y in [CGFloat(0),size.height] {
                        let mid = size.width/2
                        var p = Path()
                        p.move(to:CGPoint(x:mid-5,y:y))
                        p.addLine(to:CGPoint(x:mid+5,y:y))
                        p.addLine(to:CGPoint(x:mid,y:y == 0 ? 7 : y-7))
                        ctx.fill(p,with:.color(signal))
                    }
                }
            }.frame(width:start == nil ? 34 : 39,height:66)
            .animation(reduce ? nil : .easeOut(duration:0.15),value:start == nil)
        }
        .background(.black.opacity(0.7)).clipShape(RoundedRectangle(cornerRadius:9))
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:1,coordinateSpace:.local)
            .onChanged { g in
                let anchor = start ?? (x,step)
                model.dragging = true
                start = anchor
                let rounded = dragValue(anchor.0,Double(g.translation.width),anchor.1)
                if parseValue(digits(rounded)) != nil { model.book.current.raw = digits(rounded) }
            }
            .onEnded { _ in finish() })
        .onDisappear { if model.dragging { finish() } }
    }
    func finish() {
        if let start { resting = (model.book.current,start.1) }
        start = nil
        model.dragging = false
        model.save()
    }
    func tape(_ center: Double,_ span: Double,_ top: Bool) -> some View {
        Steel().frame(height:57).overlay {
            Canvas { ctx,s in
                let step = interval(span * 0.94)
                let index = Int(floor(center/step))
                for i in (index-5)...(index+5) {
                    for j in 0..<10 {
                        let x = s.width/2 + CGFloat(((Double(i)+Double(j)/10)*step-center)/span)*72
                        guard x >= 3 && x <= s.width-3 else { continue }
                        let h: CGFloat = j == 0 ? 25 : j == 5 ? 18 : 10
                        let w: CGFloat = j == 0 ? 1.6 : 0.9
                        let r = CGRect(x:x-w/2,y:top ? s.height-h : 0,width:w,height:h)
                        ctx.fill(Path(r.offsetBy(dx:1,dy:0)),with:.color(.white.opacity(0.65)))
                        ctx.fill(Path(r),with:.color(ink.opacity(j == 0 ? 1 : 0.78)))
                        if j == 0 {
                            let label = Text(digits(Double(i)*step,5)).font(.system(size:12,weight:.bold,design:.monospaced)).foregroundColor(ink)
                            let width = ctx.resolve(label).measure(in:s).width
                            if min(x,s.width-x) > width/2+4 {
                                ctx.draw(label,at:CGPoint(x:x,y:top ? 14 : s.height-14))
                            }
                        }
                    }
                }
            }
        }
    }
}
