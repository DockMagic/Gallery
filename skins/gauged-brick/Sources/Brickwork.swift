import SwiftUI

// Sparse fired-clay mottling. The tile is computed once and sampled only on masonry.
private enum Clay {
    static let texture: Image? = {
        let n = 96
        var pixels = [UInt8]()
        for y in 0..<n {
            for x in 0..<n {
                let sample = noise(y*n+x) * 0.79 + noise((y/2)*n+x/3) * 0.36
                let alpha = UInt8(abs(sample)*48)
                let value: UInt8 = sample < 0 ? 0 : alpha
                pixels.append(contentsOf:[value,value,value,alpha])
            }
        }
        guard let source = CGDataProvider(data: Data(pixels) as CFData),
              let bitmap = CGImage(width:n, height:n, bitsPerComponent:8, bitsPerPixel:32,
                                   bytesPerRow:n*4, space:CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                                   provider:source, decode:nil, shouldInterpolate:true, intent:.defaultIntent)
        else { return nil }
        return Image(decorative:bitmap, scale:1)
    }()
}

extension Color {
    static func stone(_ hex: Int) -> Color {
        Color(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255,
              blue: Double(hex & 255)/255)
    }
}

private func polygon(_ points: [CGPoint]) -> Path {
    Path { p in
        p.addLines(points)
        p.closeSubpath()
    }
}

extension GraphicsContext {
    mutating func wash(_ p: Path, _ a: Int, _ b: Int, sideways: Bool = false) {
        let r = p.boundingRect
        let finish = CGPoint(x: sideways ? r.maxX : r.minX, y: sideways ? r.minY : r.maxY)
        fill(p, with: .linearGradient(Gradient(colors: [.stone(a), .stone(b)]),
                                      startPoint: r.origin, endPoint: finish))
    }

    mutating func flat(_ p: Path, _ hex: Int, _ alpha: Double = 1) {
        fill(p, with: .color(.stone(hex).opacity(alpha)))
    }
}

private let rubbers = [
    (0xd46139,0x94321f), (0xb9472a,0x82271c), (0xe47a48,0xab3e24),
    (0xc55935,0x913221), (0xae4126,0x752119), (0xce4d2b,0x963323),
    (0xd86a42,0xa03a22), (0xb9472a,0x862819), (0xe17241,0xa23d29)
]

// Only the courses belonging to a changed tile interpolate.
struct BrickCourse: View, Animatable {
    let run: Course
    var phase: CGFloat
    var pressure: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(phase, pressure) }
        set { phase = newValue.first; pressure = newValue.second }
    }

    var body: some View {
        Canvas { g, _ in
            let r = run
            g.translateBy(x:-r.bounds.minX, y:-r.bounds.minY)
            let base = Path(CGRect(origin:r.point(r.start,r.low),
                                   size:CGSize(width:r.vertical ? r.high-r.low : r.end-r.start,
                                               height:r.vertical ? r.end-r.start : r.high-r.low)))
            // The reveal belongs to the joint, leaving the stone inside smooth.
            if !r.vertical && r.room > 3 {
                g.stroke(base, with:.color(.stone(0x50210e).opacity(0.23)),lineWidth:2.7)
            }
            g.stroke(base, with: .color(.stone(0x592519).opacity(0.7)), lineWidth: 0.95)
            g.flat(base, 0xe8cdb0)
            for i in 0..<r.count {
                drawBrick(&g, i: i, rise: r.lift(i, at: phase) * (1-pressure))
            }
        }
    }

    private func drawBrick(_ g: inout GraphicsContext, i: Int, rise: CGFloat) {
        let r = run
        let code = r.seed + 179*i
        let gap = min(0.56 + noise(code)*0.10, r.step * 0.10)
        let u0 = r.joint(i, far: false)+gap, u1 = r.joint(i+1, far: false)-gap
        let u2 = r.joint(i+1, far: true)-gap, u3 = r.joint(i, far: true)+gap
        let pad = min(0.52,(r.high-r.low)*0.09)
        let a = r.low+pad, b = a
        let c = r.high-pad, d = c
        let thickness = d-a
        guard thickness > 0.6 else { return }
        let foot = [r.point(u0,a),r.point(u1,b),r.point(u2,c),r.point(u3,d)]
        let base = polygon(foot)
        g.flat(base, 0x38120c)

        // The brick pivots on its outer arris where another tile limits travel.
        // A free leading edge also moves bodily into the bordering course.
        let lift = min(4.35, 0.51*thickness + r.room) * rise
        let lead = min(lift, r.room*rise)
        let near = r.direction < 0 ? -lead : lift
        let far = r.direction < 0 ? -lift : lead
        let sink = min(1.3,0.18*thickness)*pressure
        let light = min(0.44,thickness*0.06)
        let depth = light+sink
        // The upstanding edge projects toward the viewer.
        let widen = 0.37*rise
        let lean = min(0.56,0.085*thickness)*rise
        let face = [r.point(u0-widen, a+near+depth+lean),r.point(u1+widen,b+near+depth),
                    r.point(u2+widen,c+far-depth-lean),r.point(u3-widen,d+far-depth)]
        let shape = polygon(face)
        if lift > 0.01 {
            // Leave a crisp contact shadow in the open joint behind the heel.
            let j = r.direction < 0 ? 3 : 0, k = r.direction < 0 ? 2 : 1
            let offset = -r.direction*lift*0.67
            let dx: CGFloat = r.vertical ? offset : 0
            let dy: CGFloat = r.vertical ? 0 : offset
            let flank = polygon([face[j],face[k],
                                 CGPoint(x:face[k].x+dx, y:face[k].y+dy),
                                 CGPoint(x:face[j].x+dx, y:face[j].y+dy)])
            g.wash(flank, r.direction < 0 ? 0x9e321c : 0x692215,
                   r.direction < 0 ? 0x58180e : 0xcc562c, sideways: r.vertical)
        }
        let pair = rubbers[min(rubbers.count-1,Int((noise(code+21)+1)*4.5))]
        g.wash(shape, pair.0, pair.1)
        if rise > 0 {
            g.flat(shape, 0xffa557, rise*0.52)
        }
        if let texture = Clay.texture {
            g.fill(shape, with:.tiledImage(texture, origin:CGPoint(x:near,y:far)))
        }
        if pressure > 0 { g.flat(shape, 0x411612, pressure*0.34) }
        var bevel = g
        bevel.clip(to: shape)
        let bevelA = 1, bevelB = 3
        var top = Path()
        top.addLines([face[bevelA], face[0], face[bevelB]])
        bevel.stroke(top, with: .color(.stone(0xffcf91).opacity(0.52+rise*0.36)), lineWidth: min(thickness*0.37,1.3+rise*1.45))
        var shade = Path()
        shade.addLines([face[bevelA], face[2], face[bevelB]])
        bevel.stroke(shade, with: .color(.stone(0x4b160e).opacity(0.66)), lineWidth: min(thickness*0.24,1.46))
    }
}

struct BrickWall: View {
    let masonry: Masonry
    var body: some View {
        Canvas { g, size in
            let k = masonry.scale, width = size.width, height = size.height
            let area = CGRect(origin: .zero, size: size)
            g.flat(Path(area), 0xe9d3b5)
            let rows = max(1, Int((height/(8.6*k)).rounded()))
            let row = height / CGFloat(rows)
            let half = row * 1.34
            for j in 0..<rows {
                let y = CGFloat(j)*row
                let l = j%2 == 0 ? 0.0 : -1.5*half
                var x = l
                var index = 0
                while x < width {
                    let mark = (index + j*123)*17
                    let header = index%2 == 0
                    let units = (index/2)*3 + (header ? 1 : 3)
                    var end = l + CGFloat(units)*half + noise(mark)*0.65
                    if end > width-3 { end = width }
                    let box = CGRect(x:x, y:y, width:end-x, height:row).insetBy(dx:0.56, dy:0.58)
                    let brick = Path(roundedRect:box, cornerRadius:0.68)
                    if !masonry.stones.contains(where: { $0.contains(box) }) {
                        g.flat(brick, 0x5b211a)
                        let tint = rubbers[Int(4*(1+noise(mark+6)))]
                        let face = box.insetBy(dx:0.38,dy:0.68).offsetBy(dx:-0.12,dy:-0.27)
                        let cut = Path(roundedRect:face, cornerRadius:0.55)
                        g.wash(cut,tint.0,tint.1)
                        if header { g.flat(cut,0x561817,0.30) }
                        g.flat(Path(CGRect(x:face.minX+0.3, y:face.minY, width:max(0,face.width-0.6), height:0.58)),0xffbd87,0.67)
                    }
                    index += 1
                    x = end
                }
            }
            if let texture = Clay.texture {
                g.fill(Path(area), with:.tiledImage(texture))
            }
            var stone = Path()
            for rect in masonry.stones { stone.addRect(rect) }
            g.wash(stone,0xf8efdc,0xe9dbc1)
            for seam in masonry.seams {
                g.wash(Path(seam),0x946a4d,0xc3a17f)
            }
        }
    }
}

// Draw the overhanging stones last so the sunlight stays on the clay.
struct Coping: View {
    let masonry: Masonry
    let side, left: Bool

    var body: some View {
        Canvas { g, _ in
            if let r = masonry.divider {
                g.flat(Path(r),0x735442)
                g.wash(Path(r.insetBy(dx:0,dy:0.8)),0xffefd4,0xc8ab88)
                g.flat(Path(CGRect(x:r.minX,y:r.minY+1,width:r.width,height:0.8)),0xfff6dc)
            }
            for rect in masonry.blocks {
                drawStones(&g, rect)
            }
        }
    }

    private func drawStones(_ g: inout GraphicsContext, _ rect: CGRect) {
        let length = side ? rect.height : rect.width
        let depth = masonry.cap
        // Local v runs from the projecting lip toward the outside of the Dock.
        func block(_ u: CGFloat, _ v: CGFloat, _ du: CGFloat, _ dv: CGFloat) -> Path {
            if !side { return Path(CGRect(x:rect.minX+u,y:rect.minY+v,width:du,height:dv)) }
            let x = left ? rect.maxX-v-dv : rect.minX+v
            return Path(CGRect(x:x,y:rect.minY+u,width:dv,height:du))
        }
        let shade = block(0,-2.3,length,2.3)
        let start = side ? CGPoint(x:left ? rect.maxX : rect.minX,y:rect.minY) : rect.origin
        let end = side ? CGPoint(x:start.x+(left ? 2.3 : -2.3),y:start.y) : CGPoint(x:start.x,y:start.y-2.3)
        g.fill(shade,with:.linearGradient(Gradient(colors:[.stone(0x35120a).opacity(0.61),.clear]),
                                          startPoint:start,endPoint:end))
        g.flat(Path(rect),0x634b39)
        let count = max(1,Int((length/(61*masonry.scale)).rounded()))
        var u: CGFloat = 0
        for i in 1...count {
            let joint = i == count ? length : length*CGFloat(i)/CGFloat(count)+noise(i*29)*9
            let width = joint-u-1.2
            if width > 0 {
                let x = u+0.6
                let lip = depth*0.54
                // Bright sloping top and a projecting nosing above a recessed fascia.
                let stone = [0xc3b397,0xdac6a7,0xcdbda3,0xbfa98b]
                g.wash(block(x,0,width,lip),0xfff5dc,stone[i%stone.count],sideways:side)
                g.flat(block(x,lip-0.8,width,0.85),0xfff4d9)
                g.flat(block(x,lip,width,depth-lip),0x755441)
                g.wash(block(x,lip+0.85,width,depth-lip-1.4),0x947b62,
                       i%2 == 0 ? 0xdfc9a9 : 0xc7b18e,sideways:side)
                g.flat(block(x,0,0.85,depth-0.5),0xffffe5,0.65)
                g.flat(block(x+width-0.75,0,0.75,depth-0.5),0x865843,0.48)
            }
            u = joint
        }
    }
}
