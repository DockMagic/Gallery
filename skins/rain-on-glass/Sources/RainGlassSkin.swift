import DockMagicKit
import SwiftUI

struct RainGlassSkin: DockSkin {
    let id = "rain-glass"
    let name = "Rain on Glass"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: Color.cyan.opacity(0.14), pressed: Color.cyan.opacity(0.24))
    }
    func background(_ c: SkinContext) -> some View {
        let streams = Stream.routes(c)
        return ZStack {
            Canvas { g, size in city(&g, size, c.occupied) }
            DMAnimation(c, fps: 12) { time in
                Canvas { g, size in
                    for stream in streams { stream.paint(&g, Double(time)) }
                }
            }
        }.clipped()
    }
}

private func noise(_ i: Int) -> Double {
    let n = sin(Double(i)*78.233 + 2.13)*43758.5453
    return n - floor(n)
}

private let ice = Color(red: 0.62, green: 0.94, blue: 1)
private let ink = Color(red: 0.015, green: 0.04, blue: 0.115)
private func disc(_ p: CGPoint, _ r: Double, _ stretch: Double = 1) -> Path {
    Path(ellipseIn: CGRect(x:p.x-r,y:p.y-r*stretch,width:r*2,height:r*2*stretch))
}

private func city(_ g: inout GraphicsContext, _ size: CGSize, _ occupied: [CGRect]) {
    let w = size.width, h = size.height
    let rect = CGRect(origin:.zero,size:size)
    let blue = Color(red:0.14,green:0.39,blue:0.51)
    g.fill(Path(rect),with:.linearGradient(Gradient(colors:[blue,Color(red:0.09,green:0.17,blue:0.32),ink]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
    let lamps = [Color.orange,Color(red:1,green:0.75,blue:0.46),Color.cyan,ice,Color(red:1,green:0.28,blue:0.35)]
    let rows = max(1,Int(h/94))
    let band = h/Double(rows)
    g.drawLayer { layer in
        layer.addFilter(.blur(radius:2.3))
        for j in 0..<rows {
            let base = Double(j+1)*band
            var x = -4.0
            var i = j*117
            while x<w {
                let width = 13+noise(i)*23
                let height = band*(0.33+0.59*noise(i+1))
                let tower = CGRect(x:x,y:base-height,width:width+1,height:height)
                layer.fill(Path(tower),with:.color(ink.opacity(0.46+noise(i+2)*0.47)))
                for k in 0..<Int(height/7) {
                    for col in 0..<Int(width/7) {
                        let key = i*91+k*7+col
                        if noise(key)>0.55 {
                            let window = CGRect(x:x+3+Double(col)*7,y:tower.minY+4+Double(k)*7,width:3.8,height:2.6)
                            layer.fill(Path(window),with:.color(lamps[key%4].opacity(0.72)))
                        }
                    }
                }
                x += width
                i += 3
            }
        }
    }
    for i in 0..<Int(w*h/240) {
        let p = CGPoint(x:noise(i+30)*w,y:(Double(i%rows)+0.05+noise(i+66)*0.94)*band)
        let r = 3+noise(i+239)*12
        let lamp = lamps[Int(noise(i+8)*5)]
        let glow = Gradient(stops:[.init(color:lamp.opacity(0.76),location:0),.init(color:lamp.opacity(0.55),location:0.32),.init(color:lamp.opacity(0.12),location:0.55),.init(color:lamp.opacity(0),location:1)])
        g.fill(disc(p,r),with:.radialGradient(glow,center:p,startRadius:0,endRadius:r))
    }
    for frame in occupied {
        g.fill(Path(roundedRect:frame,cornerRadius:9),with:.color(ink.opacity(0.62)))
    }
    for i in 0..<Int(w*h/64) {
        let p = CGPoint(x:w*noise(i+819),y:h*noise(i+131))
        if !occupied.contains(where:{$0.contains(p)}) {
            bead(&g,p,0.42+1.03*noise(i+77),1.08)
        }
    }
    g.stroke(Path(roundedRect:rect.insetBy(dx:0.5,dy:0.5),cornerRadius:13),with:.color(ice.opacity(0.38)),lineWidth:1)
}

private func bead(_ g: inout GraphicsContext, _ p: CGPoint, _ r: Double, _ stretch: Double) {
    let dy = r*stretch
    let body = disc(p,r,stretch)
    let top = CGPoint(x:p.x,y:p.y-dy)
    let bottom = CGPoint(x:p.x,y:p.y+dy)
    g.fill(body,with:.linearGradient(Gradient(colors:[ink.opacity(0.95),ink.opacity(0.53),ice.opacity(0.92)]),startPoint:top,endPoint:bottom))
    if r>1.4 {
        g.stroke(body,with:.color(ice.opacity(0.46)),lineWidth:0.46)
        g.fill(disc(CGPoint(x:p.x+0.18*r,y:p.y+dy*0.61),r*0.43,0.39),with:.color(.white.opacity(0.84)))
    }
    g.fill(disc(CGPoint(x:p.x-r*0.32,y:p.y-dy*0.45),max(0.34,r*0.24)),with:.color(.white))
}

// One point per unit of distance, including travel sideways along a tile's upper lip.
private struct Stream {
    let points: [CGPoint]
    let radius: Double
    let seed: Int

    static func routes(_ c: SkinContext) -> [Stream] {
        let w = c.size.width, h = c.size.height
        guard w>10, h>10 else { return [] }
        let frames = c.occupied.sorted { $0.minY < $1.minY }
        let side = h>w
        var result = [Stream]()
        let count = side ? max(3,Int(h/42)) : max(2,Int(w/32))
        for i in 0..<count {
            let key = i*13+17
            let startX = side ? w*(0.15+0.7*noise(key)) : w*(Double(i)+0.15+0.7*noise(key))/Double(count)
            let startY = side ? max(0,Double(i)*h/Double(count)-25) : 0
            let endY = side ? min(h,startY+155+70*noise(key+5)) : h
            let r = min(3.5, min(w,h)*0.048)*(0.71+0.29*noise(key+4))
            let margin = r+0.6
            var x = startX
            var path = [CGPoint]()
            var clearance = r
            var target = startX
            for row in Int(startY)...Int(endY) {
                let y = Double(row)
                let wave = sin(y*0.21+Double(key))*1.5+sin(y*0.084+Double(i))*3
                var next = target+wave
                var lo = margin, hi = w-margin
                for f in frames where y >= f.minY-margin-1 && y <= f.maxY+margin {
                    let corner = min(9,min(f.width,f.height)*0.45)
                    let edge = min(corner+margin, max(0,corner+max(f.minY-y,y-f.maxY)))
                    let inset = corner - sqrt(max(0,pow(corner+margin,2)-edge*edge))
                    if target < f.midX {
                        hi = min(hi,f.minX+inset)
                    } else {
                        lo = max(lo,f.maxX-inset)
                    }
                }
                if lo>hi {
                    // Even narrow gutters keep the centre of the stream outside the tile.
                    let halfGap = max(0.8,margin+(hi-lo)*0.5)
                    clearance = min(clearance,halfGap*0.78)
                    next = (lo+hi)*0.5 + wave*halfGap*0.048
                } else {
                    next = max(lo,min(hi,next))
                }
                if abs(next-target)>5 { target = next }
                if path.isEmpty && y>margin { x = next }
                let steps = max(1,Int(ceil(abs(next-x))))
                for step in 1...steps {
                    let px = x+(next-x)*Double(step)/Double(steps)
                    path.append(CGPoint(x:px,y:max(margin,y)))
                }
                x = next
            }
            result.append(Stream(points:path,radius:clearance,seed:key))
        }
        return result
    }

    func paint(_ g: inout GraphicsContext, _ t: Double) {
        let n = points.count-1
        guard n>5 else { return }
        let wait = 1.7+noise(seed+2)*3.4
        let run = Double(n)/(28+noise(seed+1)*18)
        let period = wait+run+1.6
        let age = (t+noise(seed+9)*period).truncatingRemainder(dividingBy:period)
        let u = min(1,max(0,(age-wait)/run))
        let progress = u*(0.54+0.46*u) - 0.019*sin(u*6*Double.pi)
        let index = min(n,max(0,Int(progress*Double(n))))
        let fade = max(0,age-wait-run)
        var volume = pow(radius*(0.42+0.36*min(1,age/wait)),3)
        for k in 1...max(1,n/21) {
            let pos = Int((Double(k)-0.55+0.32*noise(seed+k))*Double(n)/Double(max(1,n/21)))
            let small = radius*(0.31+0.28*noise(seed+k+48))
            if pos<=index+2 {
                volume += small*small*small
            } else {
                bead(&g,points[pos],small*min(1,0.35+age*0.36),1.03)
            }
        }
        if index>1 {
            let start = max(0,index-65)
            var trail = Path()
            trail.addLines(Array(points[start...index]))
            let tint = ice.opacity(0.75*max(0,1-fade/1.6))
            g.stroke(trail,with:.color(ink.opacity(0.28*(1-fade/1.6))),style:StrokeStyle(lineWidth:radius*1.12,lineCap:.round,lineJoin:.round))
            g.stroke(trail,with:.linearGradient(Gradient(colors:[ice.opacity(0),tint]),startPoint:points[start],endPoint:points[index]),lineWidth:1.12)
        }
        var head = g
        head.opacity = max(0,1-fade*3)
        bead(&head,points[index],min(radius,pow(volume,1.0/3)),1.04+0.31*u)
    }
}
