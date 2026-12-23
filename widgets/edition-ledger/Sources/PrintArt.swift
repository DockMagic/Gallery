import SwiftUI

let midnightInk = Color(red: 0.065, green: 0.18, blue: 0.235)
let fadedInk = Color(red: 0.28, green: 0.34, blue: 0.34)
let cinnabar = Color(red: 0.68, green: 0.195, blue: 0.09)
let cotton = Color(red: 0.99, green: 0.959, blue: 0.855)

private struct Grain {
    var seed: UInt64 = 78
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }
}

struct CottonSheet: View {
    var warm = false
    var body: some View {
        Canvas { g, size in
            var noise = Grain()
            let w = size.width, h = size.height
            let tooth = min(2.8, h * 0.046)
            let r = CGRect(x: tooth, y: tooth, width: w-2*tooth, height: h-2*tooth-1)
            var p = Path()
            for side in 0..<4 {
                let n = max(1, Int((side % 2 == 0 ? w : h) * 1.6))
                for i in 0..<n {
                    let t = CGFloat(i)/CGFloat(n)
                    let f = tooth * ((noise.next()-0.5)*1.32 + sin(t*47)*0.21)
                    let point: CGPoint
                    switch side {
                    case 0: point = CGPoint(x:r.minX+r.width*t,y:r.minY+f)
                    case 1: point = CGPoint(x:r.maxX+f,y:r.minY+r.height*t)
                    case 2: point = CGPoint(x:r.maxX-r.width*t,y:r.maxY+f)
                    default: point = CGPoint(x:r.minX+f,y:r.maxY-r.height*t)
                    }
                    if i == 0 && side == 0 { p.move(to: point) } else { p.addLine(to: point) }
                }
            }
            p.closeSubpath()
            var lower = g
            lower.translateBy(x: 0,y: min(1.9,tooth))
            lower.fill(p, with: .color(Color(red:0.65,green:0.55,blue:0.41)))
            g.fill(p, with:.linearGradient(Gradient(colors:[.white, warm ? Color(red:1,green:0.9,blue:0.72) : cotton,Color(red:0.932,green:0.878,blue:0.759)]),startPoint:.zero,endPoint:CGPoint(x:w,y:h)))
            g.stroke(p,with:.color(.white.opacity(0.62)),lineWidth:0.65)
            g.clip(to:p)
            for k in 0..<3 {
                var fibers = Path()
                for _ in 0..<min(8000,Int(w*h*0.21)) {
                    let x = noise.next()*w, y = noise.next()*h
                    fibers.move(to:CGPoint(x:x,y:y))
                    fibers.addLine(to:CGPoint(x:x+noise.next()*2.7,y:y+noise.next()*1.9-0.95))
                }
                g.stroke(fibers,with:.color(k == 0 ? .brown.opacity(0.13) : .white.opacity(0.36)),lineWidth:0.55)
            }
        }.allowsHitTesting(false)
    }
}

// The impression uses three blue blocks and a vermilion sun. Its rise tracks stock.
struct Woodcut: View {
    let fraction: CGFloat
    let seed: Int
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            guard w > 3, h > 3 else { return }
            let rim = min(4, max(1.35, h*0.057))
            let box = CGRect(origin:.zero,size:size).insetBy(dx:rim,dy:rim)
            g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[Color.brown.opacity(0.68), .white, .white]),startPoint:.zero,endPoint:CGPoint(x:w*0.45,y:h)))
            g.stroke(Path(box.insetBy(dx:-rim*0.5,dy:-rim*0.5)),with:.color(.brown.opacity(0.21)),lineWidth:rim*0.48)
            g.clip(to:Path(box))
            g.translateBy(x:rim,y:rim)
            let a = box.width, b = box.height
            let rect = CGRect(x:0,y:0,width:a,height:b)
            var rand = Grain(seed: UInt64(truncatingIfNeeded: seed))
            let jade = Color(red:0.13,green:0.395,blue:0.46)
            let mist = Color(red:0.58,green:0.725,blue:0.706)
            let red = Color(red:0.88,green:0.247,blue:0.114)
            g.fill(Path(rect),with:.linearGradient(Gradient(colors:[jade.opacity(0.45),cotton,cotton]),startPoint:.zero,endPoint:CGPoint(x:0,y:b*0.92)))
            g.fill(Path(rect),with:.color(jade.opacity(0.38*(1-fraction))))
            let radius = min(a*0.235,b*0.237)
            let cx = a * (0.54 + 0.19 * rand.next())
            let cy = b*0.68 - radius*(0.14+1.58*fraction)
            let sun = Path(ellipseIn:CGRect(x:cx-radius,y:cy-radius,width:radius*2,height:radius*2))
            g.fill(sun,with:.color(red))
            func scratch(_ x: CGFloat, _ y: CGFloat, _ len: CGFloat, _ ht: CGFloat, _ ink: Color) {
                var line = Path()
                line.move(to:CGPoint(x:x,y:y))
                line.addLine(to:CGPoint(x:x+len*0.23,y:y-ht))
                line.addLine(to:CGPoint(x:x+len,y:y-ht*0.5))
                line.addLine(to:CGPoint(x:x+len*0.67,y:y+ht*0.35))
                g.fill(line,with:.color(ink))
            }
            for _ in 0..<Int(a*0.24) {
                scratch(rand.next()*a,rand.next()*b*0.56,a*0.24*rand.next(),0.65,cotton.opacity(0.54))
            }
            for layer in 0...2 {
                let color = [mist,jade,midnightInk][layer]
                let d = CGFloat(layer)
                var mountain = Path()
                mountain.move(to:CGPoint(x:0,y:b))
                let n = max(15,Int(a))
                let phase = rand.next()*3
                for i in 0...n {
                    let u = CGFloat(i)/CGFloat(n)
                    let x = a*u
                    let ridge = layer == 1 ? 1-u : u
                    let ridgeHeight = 0.31 + d*0.105 + ridge*0.39
                    let y = b*(ridgeHeight + 0.058*sin(u*10+phase) + 0.019*cos(u*25+phase)) + rand.next()*1.45
                    mountain.addLine(to:CGPoint(x:x,y:y))
                    if layer == 2 && i%3 == 0 && u < 0.36 {
                        let ht = (1-u*2.5)*b*(0.05+rand.next()*0.23)
                        for j in 1...5 {
                            let t = CGFloat(j)/5
                            scratch(x-ht*t*0.22,y-ht*(1-t),ht*t*0.44,ht*0.34,color)
                        }
                    }
                }
                mountain.addLine(to:CGPoint(x:a,y:b))
                g.fill(mountain,with:.color(color))
                var cut = g
                cut.clip(to:mountain)
                var lines = Path()
                for _ in 0..<Int(a*2) {
                    let x = rand.next()*a, y = rand.next()*b
                    lines.move(to:CGPoint(x:x,y:y))
                    lines.addLine(to:CGPoint(x:x+(layer == 1 ? 1 : -1)*rand.next()*a*0.06,y:y+b*0.062))
                }
                cut.stroke(lines,with:.color(cotton.opacity(0.24)),lineWidth:0.65)
            }
            let water = CGRect(x:0,y:b*0.704,width:a,height:b*0.3)
            g.fill(Path(water),with:.linearGradient(Gradient(colors:[mist,jade,midnightInk]),startPoint:CGPoint(x:0,y:water.minY),endPoint:CGPoint(x:0,y:b)))
            for _ in 0..<Int(a*1.25) {
                scratch(rand.next()*a,b*(0.71+rand.next()*0.29),a*rand.next()*0.14,0.8,cotton.opacity(0.8))
            }
            for i in 0..<12 {
                let len = radius*(0.26+rand.next()*0.9)
                scratch(cx-len/2+(rand.next()-0.5)*radius*0.6,b*(0.72+CGFloat(i)*0.022),len,max(0.45,b*0.014),i%3 == 1 ? cotton : red)
            }
            for i in 0..<3 where a > 38 {
                let x = a*[0.21,0.31,0.4][i], y = b*[0.22,0.15,0.25][i]
                let s = min(a,b)*0.06
                var wing = Path()
                wing.move(to:CGPoint(x:x-s,y:y-s*0.33))
                wing.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:x-s*0.3,y:y-s*0.38))
                wing.addQuadCurve(to:CGPoint(x:x+s,y:y-s*0.45),control:CGPoint(x:x+s*0.24,y:y-s*0.58))
                g.stroke(wing,with:.color(midnightInk),lineWidth:max(0.9,s*0.24))
            }
            var flecks = Path()
            for _ in 0..<min(5000,Int(a*b*0.26)) {
                flecks.addRect(CGRect(x:rand.next()*a,y:rand.next()*b,width:rand.next()*1.25,height:0.6))
            }
            g.fill(flecks,with:.color(cotton.opacity(0.29)))
        }
    }
}

private let scriptLines: [Character:[[Int]]] = [
    "–":[[5,65]], "N":[[9,11,59,61]], "o":[[34,14,5,8,19,39,48,45,34]], ".":[[18,19]],
    "0":[[41,21,12,4,6,8,19,39,48,56,54,52,41]],
    "1":[[13,41,19]], "2":[[3,21,41,52,44,7,9,59]],
    "3":[[2,21,51,25,45,56,48,29,8]], "4":[[31,6,66],[51,29]],
    "5":[[61,21,5,35,46,38,19,8]], "6":[[51,31,13,5,8,19,39,47,46,35,5]],
    "7":[[2,61,34,9]], "8":[[24,12,21,41,52,44,16,7,8,19,39,48,47,24]],
    "9":[[45,15,4,12,31,51,53,29]], "/":[[60,9]],
    "A":[[9,41,59],[6,56]], "P":[[11,9],[11,41,52,44,15]]
]

struct Graphite: View, Animatable {
    let label: String
    let strip: CGFloat
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = strip
            g.translateBy(x:0,y:size.height-h)
            let active = progress < 1 && !label.isEmpty
            guard w > 5, h > 0 else { return }
            let advances: [CGFloat] = label.map { c in
                switch c {
                case " ": return 3
                case ".": return 4
                case "o": return 6
                default: return 8
                }
            }
            let width = advances.reduce(0,+)
            let unit = min(h*0.09, (w-4)/max(1,width))
            let vertical = min(h*0.09,unit*1.65)
            var start = (w - width*unit)/2
            var strokes = [[CGPoint]]()
            for (i,c) in label.enumerated() {
                for line in scriptLines[c] ?? [] {
                    var pts = [CGPoint]()
                    for v in line {
                        let x = CGFloat(v/10)+CGFloat(9-v%10)*0.12
                        let y = CGFloat(v%10)-4.5+sin(CGFloat(i)*3)*0.35
                        pts.append(CGPoint(x:start+x*unit,y:h/2+y*vertical))
                    }
                    strokes.append(pts)
                }
                start += advances[i]*unit
            }
            let tick = progress*CGFloat(strokes.count)
            var tip = CGPoint(x:w*0.2,y:h*0.75)
            for (i,pts) in strokes.enumerated() where CGFloat(i) <= tick {
                guard let first = pts.first else { continue }
                var path = Path()
                path.move(to:first)
                tip = first
                let phase = tick-CGFloat(i)
                let amount = min(1,phase/0.8)
                let reach = amount*CGFloat(pts.count-1)
                for j in 1..<pts.count {
                    let v = max(0,min(1,reach-CGFloat(j-1)))
                    if v == 0 { break }
                    let a = pts[j-1], b = pts[j]
                    tip = CGPoint(x:a.x+(b.x-a.x)*v,y:a.y+(b.y-a.y)*v)
                    path.addLine(to:tip)
                }
                // Carry the point to the next stroke without marking the paper.
                if phase > 0.8 && phase < 1 && i+1 < strokes.count, let next = strokes[i+1].first {
                    let u = (phase-0.8)*5
                    tip.x += (next.x-tip.x)*u
                    tip.y += (next.y-tip.y)*u - sin(.pi*u)*unit
                }
                let style = StrokeStyle(lineWidth:max(1,unit*0.73),lineCap:.round,lineJoin:.round)
                g.stroke(path,with:.color(.black.opacity(0.76)),style:style)
                g.stroke(path,with:.color(.gray.opacity(0.42)),lineWidth:max(0.3,unit*0.24))
            }
            if active {
                g.translateBy(x:tip.x,y:tip.y)
                let angle = -55.0 - Double(tip.x/w)*55.0
                g.rotate(by:.degrees(angle))
                let length = min(size.height-h+tip.y-2, w*0.60,h*2.2)
                guard length > 3 else { return }
                let r = min(length*0.18,max(1.7,length*0.086))
                var wood = Path()
                wood.move(to:.zero)
                wood.addLine(to:CGPoint(x:r*3,y:-r))
                wood.addLine(to:CGPoint(x:r*3,y:r))
                wood.closeSubpath()
                g.fill(wood,with:.color(Color(red:0.83,green:0.61,blue:0.36)))
                g.fill(Path(CGRect(x:r*2.9,y:-r,width:max(1,length-r*2.9),height:2*r)),
                       with:.linearGradient(Gradient(colors:[cinnabar,.orange,.yellow,cinnabar,.brown]),startPoint:CGPoint(x:0,y:-r),endPoint:CGPoint(x:0,y:r)))
                g.fill(Path(CGRect(x:length-1.7*r,y:-r,width:r,height:2*r)),with:.color(midnightInk))
                g.scaleBy(x:0.34,y:0.45)
                g.fill(wood,with:.color(.black))
            }
        }
    }
}

struct Inscription: View {
    let label: String
    let strip: CGFloat
    let event: Int
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var amount: CGFloat = 0
    var body: some View {
        Graphite(label: label,strip: strip,progress: reduce || event == 0 ? 1 : amount)
            .task {
                if event != 0 && !reduce {
                    await Task.yield()
                    withAnimation(.linear(duration:0.8)) { amount = 1 }
                }
            }
    }
}
