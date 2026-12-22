import SwiftUI

func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}
let gold = ink(0xffce79)
let cream = ink(0xffefd6)
let stageSize = CGSize(width:588,height:398)

func polygon(_ points: [CGPoint]) -> Path {
    var p = Path()
    p.addLines(points)
    p.closeSubpath()
    return p
}

func outline(_ puzzle: Puzzle, poses: [Pose]) -> Path {
    var path = Path()
    for (b,p) in zip(puzzle.blocks,poses) {
        let part = polygon(b.polygon(p))
        path = path.isEmpty ? part : path.union(part)
    }
    return path
}

func fit(_ path: Path, _ rect: CGRect) -> Path {
    let bounds = path.boundingRect
    let scale = min(rect.width/bounds.width, rect.height/bounds.height)
    return path.applying(CGAffineTransform(a:scale,b:0,c:0,d:scale,
        tx:rect.midX-bounds.midX*scale, ty:rect.midY-bounds.midY*scale))
}

extension GraphicsContext {
    func wash(_ path: Path, _ colors: [Color], _ start: CGPoint, _ end: CGPoint) {
        fill(path,with:.linearGradient(Gradient(colors:colors), startPoint:start,endPoint:end))
    }
    func glow(_ x: Double,_ y: Double,_ radius: Double,_ color: Color) {
        let center = CGPoint(x:x,y:y)
        let path = Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2))
        fill(path,with:.radialGradient(Gradient(colors:[color,color.opacity(0.35),color.opacity(0)]),
                                            center:center,startRadius:0,endRadius:radius))
    }
    func line(_ x:Double,_ y:Double,_ u:Double,_ v:Double,_ color:Color,_ width:Double = 1) {
        var p = Path()
        p.move(to:CGPoint(x:x,y:y))
        p.addLine(to:CGPoint(x:u,y:v))
        stroke(p,with:.color(color),lineWidth:width)
    }
    func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color) {
        fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(color))
    }
    func glint(_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
        let points = (0..<8).map { i -> CGPoint in
            let a = Double(i)*Double.pi/4
            let d = i%2 == 0 ? r : r*0.26
            return CGPoint(x:x+cos(a)*d*0.75,y:y+sin(a)*d)
        }
        fill(polygon(points),with:.color(color))
    }
}

struct Grain {
    var seed: UInt64 = 189
    mutating func next() -> Double {
        seed = seed &* 6364136223846793005 &+ 1
        return Double(seed >> 40) / 16777216
    }
}

struct Backdrop: View {
    var body: some View {
        Canvas { g, size in
            let wall = Path(CGRect(origin:.zero,size:size))
            let shades = [0xffedbd,0xffdc99,0xe5a568,0x9a5035,0x481f23].map(ink)
            g.fill(wall,with:.radialGradient(Gradient(colors:shades),center:CGPoint(x:294,y:135),startRadius:48,endRadius:315))
            var grain = Grain()
            for i in 0..<4800 {
                let x = grain.next()*588, y = grain.next()*235
                let r = grain.next()
                g.oval(x,y,1+r*3,0.6+r*1.2,(i%2 == 0 ? Color.white : ink(0x592217)).opacity(0.085))
            }
            let pool = Path(ellipseIn:CGRect(x:76,y:-80,width:436,height:420))
            g.fill(pool,with:.color(ink(0xffefb7).opacity(0.19)))
            g.wash(Path(CGRect(x:0,y:0,width:588,height:46)),[ink(0x582123).opacity(0.32),.clear],.zero,CGPoint(x:0,y:46))
            g.wash(Path(CGRect(x:0,y:208,width:588,height:28)),[.clear,ink(0x72351e).opacity(0.55)],CGPoint(x:0,y:208),CGPoint(x:0,y:236))
            floor(g)
            curtain(g)
            var reflected = g
            reflected.translateBy(x:size.width,y:0)
            reflected.scaleBy(x:-1,y:1)
            curtain(reflected)
            for i in 0..<90 {
                let x = grain.next()*92 + 40
                let y = grain.next()*220+6
                g.oval(i%2 == 0 ? x : 588-x,y,1.6,1.6,cream.opacity(grain.next()*0.85))
            }
            for x in [32.0,68,108,480,520,556] {
                g.glow(x,372,23,ink(0xffaa38).opacity(0.7))
                g.oval(x,374,19,8,ink(0x36131a))
                g.oval(x,371,12,7,ink(0xffbb48))
                g.oval(x,370,9,5,ink(0xfffbc5))
            }
        }
    }

    func floor(_ g:GraphicsContext) {
        let floor = Path(CGRect(x:0,y:236,width:588,height:162))
        g.wash(floor,[0x572320,0xac5834,0x873620,0x40161a].map(ink),CGPoint(x:0,y:236),CGPoint(x:0,y:395))
        var grain = Grain()
        let rows = [236.0,250,267,288,313,343,381]
        for j in 1..<rows.count {
            let a = rows[j-1], b = rows[j]
            g.line(0,a,588,a,ink(0x310f16).opacity(0.8),1.5)
            g.line(0,a+1,588,a+1,gold.opacity(0.46))
            for i in -2...2 {
                let x = 294+Double(i)*147 + (j%2==0 ? -46 : 38)
                g.line(x,a,x+(x-294)*(b-a)/350,b,ink(0x3a1016).opacity(0.8))
            }
            for i in 0..<180 {
                let x = grain.next()*588, y = a+grain.next()*(b-a)
                g.line(x,y,x+grain.next()*84,y+grain.next(),(i%2==0 ? gold : ink(0x36101a)).opacity(0.13),0.65)
            }
        }
        g.wash(floor,[ink(0x1d0812).opacity(0.92),.clear,.clear,ink(0x1d0812).opacity(0.92)],CGPoint(x:0,y:0),CGPoint(x:588,y:0))
        g.glow(294,318,162,gold.opacity(0.26))
        g.line(0,381,588,381,ink(0xf39455),2)
        g.line(0,384,588,384,ink(0x290e14),3)
    }

    func curtain(_ g: GraphicsContext) {
        for i in 0..<6 {
            let k = Double(i)
            let w = 116-k*20, m = 49-k*8, f = 92-k*15
            var path = Path()
            path.move(to:.zero)
            path.addLine(to:CGPoint(x:w,y:-8))
            path.addQuadCurve(to:CGPoint(x:m,y:169),control:CGPoint(x:w*0.64,y:117))
            path.addQuadCurve(to:CGPoint(x:f,y:310-k*3),control:CGPoint(x:f,y:260))
            path.addQuadCurve(to:CGPoint(x:0,y:319),control:CGPoint(x:f*0.65,y:340))
            path.closeSubpath()
            let palette = [0x30091b,0x98182a,0xc73734,0x641024,0x380d20].map(ink)
            // Follow each fold from the gathered waist down to the hem.
            var velvet = g
            velvet.clip(to:path)
            velvet.wash(path,palette,CGPoint(x:m-11,y:169),CGPoint(x:m+1,y:169))
            for j in 0..<7 {
                let t = Double(j)/7
                var pleat = Path()
                pleat.move(to:CGPoint(x:m-t*9,y:169))
                pleat.addQuadCurve(to:CGPoint(x:f-t*15,y:314-k*3),
                                   control:CGPoint(x:f-t*15,y:260))
                pleat.addLine(to:CGPoint(x:0,y:320))
                pleat.addLine(to:CGPoint(x:0,y:169))
                pleat.closeSubpath()
                let lower = [0x480d1f,0x681124,0x8d1a27,0xb72f30,0x9f1e29,0x751222,0x3d0c1d]
                velvet.fill(pleat,with:.color(ink(lower[j])))
            }
            let top = path.intersection(Path(CGRect(x:0,y:0,width:168,height:170)))
            g.wash(top,palette,CGPoint(x:w-27,y:0),CGPoint(x:w+2,y:12))
            if i == 0 {
                g.stroke(path,with:.color(ink(0xe2934e)),lineWidth:2)
            }
        }
        var tie = Path()
        tie.move(to:CGPoint(x:0,y:183))
        tie.addQuadCurve(to:CGPoint(x:49,y:166),control:CGPoint(x:31,y:181))
        for y in [0.0,5] {
            let p = tie.offsetBy(dx:0,dy:y)
            g.stroke(p,with:.color(ink(0x692e1a)),lineWidth:6)
            g.stroke(p,with:.color(ink(0xd58338)),lineWidth:4)
            g.stroke(p,with:.color(gold),lineWidth:1.3)
        }
        g.line(24,181,35,214,gold,2)
        g.oval(35,214,10,12,gold)
        for i in -4...4 {
            let x = Double(i)
            g.line(35+x,220,39+x*2,246-abs(x),i%2==0 ? gold : ink(0xb85b25),2)
        }
    }
}

let paints = [0xbe3c26,0x107f86,0xf29524,0x5353ae,0x8eb542,0xc84d69].map(ink)
let wallMap = CGAffineTransform(a:19,b:0,c:0,d:19,tx:294,ty:118)
let woodMap = CGAffineTransform(a:12,b:0,c:0,d:12,tx:294,ty:304)

struct PieceMotion {
    let index: Int
    let from: Pose
    let end: Double

    func face(_ block:Block, to:Pose, phase:Double) -> Path {
        let t = min(1,max(0,phase-end+1))
        let delta = (to.turn-from.turn+4)%4
        let angle = Double(delta == 3 ? -1 : delta)*Double.pi*t/2
        let x = from.x+(to.x-from.x)*t, y = from.y+(to.y-from.y)*t
        let start = polygon(block.polygon(Pose(x:0,y:0,turn:from.turn)))
        let rotated = start.applying(CGAffineTransform(rotationAngle:angle))
        let b = rotated.boundingRect
        return rotated.offsetBy(dx:min(10-b.maxX,max(-10-b.minX,x)),dy:min(5-b.maxY,max(-5-b.minY,y)))
    }
}

struct Puppets: View, Animatable {
    let puzzle: Puzzle
    let poses: [Pose]
    let active: Int
    let solved: Bool
    let motion: PieceMotion?
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { g,_ in
            let target = outline(puzzle, poses:puzzle.home).applying(wallMap)
            let order = poses.indices.filter { $0 != active } + [active]
            var faces = poses.indices.map { polygon(puzzle.blocks[$0].polygon(poses[$0])) }
            if let m = motion, phase < m.end, poses.indices.contains(m.index) {
                faces[m.index] = m.face(puzzle.blocks[m.index],to:poses[m.index],phase:phase)
            }
            let shadow = faces.dropFirst().reduce(faces[0]) { $0.union($1) }.applying(wallMap)
            g.fill(target,with:.color(ink(0xb55215).opacity(0.28)))
            g.drawLayer { layer in
                layer.addFilter(.blur(radius:3))
                layer.fill(shadow,with:.color(ink(0x411e16).opacity(0.55)))
            }
            g.fill(shadow,with:.color(ink(0x2b1720).opacity(0.92)))
            if !solved {
                g.stroke(faces[active].applying(wallMap),with:.color(cream.opacity(0.58)),lineWidth:1.3)
                g.stroke(target,with:.color(ink(0xfff3cb).opacity(0.9)),lineWidth:3.5)
                g.stroke(target,with:.color(ink(0x9c421a)),style:StrokeStyle(lineWidth:2,lineCap:.round,dash:[5,5]))
            } else {
                g.stroke(target,with:.color(gold),lineWidth:2)
            }
            for i in order {
                let b = faces[i].applying(woodMap).boundingRect
                let x = Double(b.midX)
                let y = Double(min(b.maxY-2,b.midY+3))
                g.oval(x+4,368,36,6,.black.opacity(0.42))
                g.oval(x,365,24,7,ink(0x311419))
                g.oval(x,363,24,5,ink(0xb26934))
                g.line(x,y,x,363,ink(0x422021),4)
                g.line(x-0.6,y,x-0.6,363,gold,1.3)
            }
            for i in order {
                block(g,faces[i].applying(woodMap),paints[i],i == active && !solved)
            }
        }
    }

    func block(_ g: GraphicsContext,_ face: Path,_ color: Color,_ selected: Bool) {
        let b = face.boundingRect
        let dx = b.midX > 294 ? -0.82 : 0.82
        for i in (1...8).reversed() {
            let copy = face.offsetBy(dx:dx*Double(i),dy:-Double(i))
            g.fill(copy,with:.color(color))
            g.fill(copy,with:.color(.black.opacity(i==8 ? 0.63 : 0.4)))
        }
        g.fill(face,with:.color(color))
        g.wash(face,[Color.white.opacity(0.27),.clear,.black.opacity(0.2)],CGPoint(x:b.minX,y:b.minY),CGPoint(x:b.maxX,y:b.maxY))
        var grain = Grain()
        var detail = g
        detail.clip(to:face)
        for i in 0..<64 {
            let x = b.minX+b.width*grain.next(), y = b.minY+b.height*grain.next()
            detail.line(x-16,y,x+grain.next()*25,y+grain.next()*2,(i%2==0 ? cream : Color.black).opacity(0.14),0.55)
        }
        detail.stroke(face,with:.color(cream.opacity(0.36)),lineWidth:4)
        g.stroke(face,with:.color(selected ? ink(0xfff5bd) : ink(0x58221d).opacity(0.6)),
                 style:StrokeStyle(lineWidth:selected ? 2.5 : 1,lineJoin:.round))
    }
}

struct Lamp: View, Animatable {
    var light: Double
    var animatableData: Double {
        get { light }
        set { light = newValue }
    }
    var body: some View {
        Canvas { g, _ in
            let cone = polygon([CGPoint(x:280,y:378),CGPoint(x:76,y:30),CGPoint(x:512,y:30),CGPoint(x:308,y:378)])
            g.wash(cone,[.clear,gold.opacity(0.11+light*0.35)],CGPoint(x:294,y:205),CGPoint(x:294,y:380))
            g.glow(294,374,68+120*light,ink(0xffbe45).opacity(0.55+0.45*light))
            if light > 0 {
                g.glow(294,140,244,ink(0xfff699).opacity(0.5*light))
                for i in 0..<10 {
                    let angle = Double(i)*Double.pi/5
                    g.glint(294+147*cos(angle),120+88*sin(angle),12*light,cream)
                }
            }
            let body = Path(roundedRect:CGRect(x:274,y:376,width:40,height:30),cornerRadius:6)
            g.wash(body,[0x2e1317,0x87502d,0x34171a,0x210e16].map(ink),CGPoint(x:274,y:376),CGPoint(x:314,y:376))
            g.oval(294,377,44,15,ink(0x481b18))
            g.oval(294,375,43,14,ink(0xb77134))
            g.oval(294,374,38,12,ink(0xffbf45))
            g.oval(294,373,32,9,ink(0xfffed8))
            g.glow(294,373,26+light*72,ink(0xffeb8a))
            for y in [387.0,392] { g.line(280,y,308,y,ink(0x1f0f11),2) }
        }
    }
}
