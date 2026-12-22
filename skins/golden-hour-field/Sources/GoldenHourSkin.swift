import DockMagicKit
import SwiftUI

func sunColor(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct GoldenHourSkin: DockSkin {
    let id = "golden-hour"
    let name = "Golden Hour"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: sunColor(0xf48709).opacity(0.2),
                   selected: sunColor(0xfffbbc).opacity(0.34), text: sunColor(0x311609),
                   secondaryText: sunColor(0x502608), separator: sunColor(0x8b4518))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }
    func background(_ c: SkinContext) -> some View { Field(c: c) }
}

struct Ear {
    let root: CGPoint
    let height, lean: Double
    let side: Bool

    var distant = false
    var narrow = false

    func angle(_ t: Double, _ bow: Double) -> Double {
        let phase: Double = root.x * 0.047 + root.y * 0.065
        let breeze = sin(t * 0.83 - phase) + 0.35 * sin(t * 1.37 - phase * 1.7)
        let direction = lean < 0 ? -1.0 : 1.0
        return lean + (narrow ? 0.028 : 0.098) * breeze + direction * bow * (narrow ? 0.13 : 0.38)
    }

    // A curved culm, flag leaf and paired tapering kernels in local coordinates.
    static let spike: Path = {
        var p = Path()
        func leaf(_ x: Double, _ y: Double, _ dx: Double, _ dy: Double, _ w: Double) {
            p.move(to: CGPoint(x:x,y:y))
            p.addQuadCurve(to: CGPoint(x:x+dx,y:y+dy), control: CGPoint(x:x+dx/2+w,y:y+dy/2))
            p.addQuadCurve(to: CGPoint(x:x,y:y), control: CGPoint(x:x+dx/2-w,y:y+dy/2))
            p.closeSubpath()
        }
        leaf(0,2,0,-17,1.05)
        leaf(0,-1,-4,-7,1.55)
        for i in 0..<3 {
            let y = -7.0 - Double(i)*2.85
            leaf(0,y,-2.65,-4.7,2.1)
            leaf(0,y-0.6,2.65,-4.7,2.1)
        }
        leaf(0,-15,0,-5.4,1.95)
        return p
    }()
}

struct Meadow {
    let ears: [Ear]
    let limit: Double
    let side: Bool
    var soil = Path()
    init(size: CGSize, side: Bool, obstacles: [CGRect], divider: CGRect?, tiles: [CGRect]) {
        self.side = side
        let w = size.width, h = size.height
        let scale = min(1.5, (side ? w : h)/50)
        limit = side ? (divider?.minY ?? h)-4 : w
        var plants = [Ear]()
        // Stable irregular spacing keeps the field still when the pointer moves.
        var seed: UInt64 = 731
        func noise() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed & 65535)/65536
        }
        if side {
            for (i,r) in tiles.enumerated() {
                let y = min(limit-2,r.maxY-1)
                for j in 0...1 {
                    let sign = j == 0 ? 1.0 : -1.0
                    let major = (i+j)%2 == 0
                    let x = j == 0 ? 1.5 : w-1.5
                    let span = scale*(major ? 12 : 9)
                    let area = CGRect(x:min(x,x+sign*span),y:y-34*scale,width:span,height:35*scale)
                    guard !obstacles.contains(where: { $0.intersects(area) }) else { continue }
                    soil.move(to:CGPoint(x:x,y:y+1))
                    soil.addQuadCurve(to:CGPoint(x:x+sign*span,y:y+1),
                                      control:CGPoint(x:x+sign*span*0.33,y:y-6*scale))
                    soil.closeSubpath()
                    for k in 0..<(major ? 3 : 2) {
                        let height = min(y-6,scale*([20.0,major ? 30 : 24,14][k]+3*noise()))
                        let root = CGPoint(x:x+sign*scale*(2.1+Double(k)*1.12),y:y)
                        let lean = sign * [0.014,0.026,0.18][k]
                        plants.append(Ear(root:root,height:height,lean:lean,side:true,distant:k==0,narrow:true))
                    }
                }
            }
        } else {
            // The rear layer follows a shallow rolling ridge.
            for far in [true,false] {
                var x = 12.0
                while x < w-11 {
                    let wave = sin(x*0.065/scale)
                    let height = scale*(far ? 10+noise()*3+wave : 8.8+noise()*4.5)
                    let lean = (noise()-0.5)*0.78
                    let reach = height*0.88
                    let box = CGRect(x:x-reach,y:h-height-3,width:2*reach,height:height+3)
                    if !obstacles.contains(where: { $0.intersects(box) }) {
                        plants.append(Ear(root:CGPoint(x:x,y:h-2),height:height,lean:lean,side:false,distant:far))
                    }
                    x += scale*(far ? 4+noise()*6+2*wave : 6+noise()*9+4*wave)
                }
            }
            // Fan taller stems through the open seams between labels.
            var seams = zip(tiles,tiles.dropFirst()).map { ($0.maxX+$1.minX)/2 }
            seams.append(8)
            if let d = divider {
                seams.append((d.minX+(tiles.last?.maxX ?? d.minX-10))/2)
                let edge = obstacles.filter { $0.minX > d.maxX }.map { $0.minX }.min() ?? w
                seams.append((d.maxX+edge)/2)
            }
            seams.append(w-8)
            for x in seams {
                let room = obstacles.map { max($0.minX-x,x-$0.maxX) }.min() ?? w
                guard room >= 3 else { continue }
                let corner = x <= 9 || x >= w-9
                let sign = x > w/2 ? -1.0 : 1.0
                for k in 0...2 {
                    let height = min(h-7,scale*([15.0,21+noise()*5,12][k]))
                    let lean = [0.13,0.012,-0.16][k]
                    let root = CGPoint(x:x+sign*(corner ? 2 : 0),y:h-(corner ? 3 : 2))
                    let reach = abs(lean)*height + height*0.04 + 2.6
                    if room < reach && k != 1 { continue }
                    plants.append(Ear(root:root,height:height,lean:sign*lean,side:false,distant:k==0,narrow:true))
                }
            }
            soil.move(to:CGPoint(x:0,y:h))
            for x in stride(from:0.0,through:w,by:2) {
                soil.addLine(to:CGPoint(x:x,y:h-2-noise()*2.4))
            }
            soil.addLine(to:CGPoint(x:w,y:h))
            soil.closeSubpath()
        }
        ears = plants.filter { $0.distant } + plants.filter { !$0.distant }
    }
}

struct Field: View {
    let c: SkinContext
    @State private var entered = Date.distantPast
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let side = c.edge != .bottom
        let obstacles = [c.addButton,c.pinButton,c.settingsButton,c.separator].compactMap { $0?.insetBy(dx:-2,dy:-2) }
        let meadow = Meadow(size:c.size,side:side,obstacles:obstacles,divider:c.separator,tiles:c.tiles)
        let focus = (c.pressedIndex ?? c.hoveredIndex).flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        let rim = RoundedRectangle(cornerRadius:12,style:.continuous)
        ZStack {
            LinearGradient(colors:[0xe79743,0xffd77d,0xffe6a1,0xffda80,0xefa038].map(sunColor),
                           startPoint:side ? .leading : .top,endPoint:side ? .trailing : .bottom)
            if let r = focus {
                RoundedRectangle(cornerRadius:min(10,min(r.width,r.height)*0.22))
                    .fill(LinearGradient(colors:[sunColor(0xfffbe0),sunColor(0xffed98),sunColor(0xffb613)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:min(10,min(r.width,r.height)*0.22)).strokeBorder(sunColor(0xb55a09),lineWidth:1.25))
                    .frame(width:r.width,height:r.height).position(x:r.midX,y:r.midY)
            }
            meadow.soil.fill(sunColor(0x8d400b).opacity(0.72))
            Canvas { g,s in
                let y = side ? meadow.limit-5 : s.height-6
                let x = side ? s.width-3 : meadow.limit
                var horizon = Path()
                horizon.move(to:CGPoint(x:3,y:y))
                if !side, let gear = c.settingsButton {
                    let low = min(s.height-1.5,max(y,gear.maxY+1))
                    horizon.addLine(to:CGPoint(x:gear.minX-9,y:y))
                    horizon.addLine(to:CGPoint(x:gear.minX-1,y:low))
                    horizon.addLine(to:CGPoint(x:gear.maxX+1,y:low))
                }
                horizon.addLine(to:CGPoint(x:x,y:y))
                g.stroke(horizon,with:.color(sunColor(0xb65e14).opacity(0.48)),lineWidth:0.8)
                g.translateBy(x:0,y:-1)
                g.stroke(horizon,with:.color(sunColor(0xfff7bb)),lineWidth:0.8)
            }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,s in
                    let progress = reduce ? 1 : min(1,max(0,Date().timeIntervalSince(entered)/0.58))
                    let bow = progress*progress*(3-2*progress)
                    let extent = side ? s.height : s.width
                    for i in 0..<Int(extent/39) {
                        let n = Double(i), phase = n*4.71
                        let centerA = 22+n*39
                        let centerB = (side ? s.width : s.height)*(0.43+0.21*sin(n*7.9))
                        let a = centerA + 7*sin(t*0.35+phase)
                        let b = centerB+5*cos(t*0.51+phase)
                        let point = CGPoint(x:side ? b : a,y:side ? a : b)
                        let radius = 6+Double(i%3)*2.6
                        let bounds = CGRect(x:point.x-radius,y:point.y-radius,width:radius*2,height:radius*2)
                        let reach = radius+7
                        let travel = CGRect(x:(side ? centerB : centerA)-reach,y:(side ? centerA : centerB)-reach,width:2*reach,height:2*reach)
                        if obstacles.contains(where: { $0.intersects(travel) }) { continue }
                        let light = sunColor(0xfffee0).opacity(0.46+0.14*sin(t*0.66+phase))
                        g.fill(Path(ellipseIn:bounds),with:.radialGradient(Gradient(colors:[light,light.opacity(0.8),light.opacity(0)]),center:point,startRadius:0,endRadius:radius))
                    }
                    for ear in meadow.ears {
                        let p = ear.root
                        let lit = focus.map { side ? ($0.minY...$0.maxY).contains(p.y-9) : ($0.minX...$0.maxX).contains(p.x) } ?? false
                        var brush = g
                        brush.translateBy(x:p.x,y:p.y)
                        let unit = min(ear.height/19,side ? 0.94 : 0.88)
                        let stem = max(0,ear.height-unit*20)
                        let ink = sunColor(ear.distant ? 0xb95a0e : 0x783007).opacity(ear.distant ? 0.38 : 0.66)
                        brush.rotate(by:.radians(ear.angle(t,lit ? bow : 0)))
                        if stem > 0 {
                            var blade = Path()
                            blade.move(to:.zero)
                            blade.addQuadCurve(to:CGPoint(x:0,y:-stem-2),control:CGPoint(x:-1.4,y:-stem/2))
                            brush.stroke(blade,with:.color(lit ? sunColor(0xe58700) : ink),lineWidth:1.1)
                            brush.translateBy(x:0,y:-stem)
                        }
                        brush.scaleBy(x:unit*(ear.distant ? 0.92 : 1.16),y:unit)
                        if lit {
                            brush.stroke(Ear.spike,with:.color(sunColor(0xfffaac)),lineWidth:1.25)
                            brush.fill(Ear.spike,with:.color(sunColor(0xe58700)))
                        } else {
                            brush.fill(Ear.spike,with:.color(ink))
                        }
                    }
                }
            }
            rim.strokeBorder(sunColor(0x9a4b13).opacity(0.72),lineWidth:1)
            rim.inset(by:1).strokeBorder(sunColor(0xffefaa).opacity(0.85),lineWidth:0.8)
        }
        .clipShape(rim)
        .onChange(of:focus) { _,_ in entered = Date() }
    }
}
