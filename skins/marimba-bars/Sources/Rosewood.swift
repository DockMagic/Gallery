import SwiftUI

extension GraphicsContext {
    mutating func wash(_ path: Path, _ colors: [Int], _ a: CGPoint, _ b: CGPoint, alpha: Double = 1) {
        let stops = colors.map { Color(hex: $0).opacity(alpha) }
        fill(path, with: .linearGradient(Gradient(colors: stops), startPoint: a, endPoint: b))
    }

    mutating func line(_ path: Path, _ color: Int, _ width: CGFloat, _ alpha: Double = 1) {
        stroke(path, with: .color(Color(hex: color).opacity(alpha)),
               style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func oval(_ p: CGPoint, _ x: CGFloat, _ y: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: p.x-x, y: p.y-y, width: 2*x, height: 2*y))
}

struct Rosewood {
    let r: CGRect
    let seed: Int
    var topFlex: CGFloat = 0
    var lowFlex: CGFloat = 0
    var field: Path?
    var radius: CGFloat { min(r.height*0.20, r.width*0.22, 11) }
    var arch: CGFloat { min(1.65, radius*0.20) }

    // Split the perimeter at the two strike points so the light fronts follow
    // the very same curves as the cut ends, even on a five-wide key.
    func limb(_ left: Bool, _ upper: Bool, inward: Bool = false) -> Path {
        let sx: CGFloat = left ? 1 : -1
        let sy: CGFloat = upper ? 1 : -1
        let x = left ? r.minX : r.maxX
        let y = upper ? r.minY : r.maxY
        let a = pt(x, r.midY)
        let b = pt(x, y + sy * (arch + radius))
        let c = pt(x + sx * radius, y + sy * arch)
        let corner = pt(x, c.y)
        let d = pt(r.midX, y + (upper ? topFlex : lowFlex))
        let top = pt(c.x + (r.midX-c.x)*0.46,d.y)
        var p = Path()
        if inward {
            p.move(to: d)
            p.addQuadCurve(to: c, control: top)
            p.addQuadCurve(to: b, control: corner)
            p.addLine(to: a)
        } else {
            p.move(to: a)
            p.addLine(to: b)
            p.addQuadCurve(to: c, control: corner)
            p.addQuadCurve(to: d, control: top)
        }
        return p
    }

    var outline: Path {
        var p = Path()
        for (left,upper,back) in [(true,true,false),(false,true,true),(false,false,false),(true,false,true)] {
            limb(left,upper,inward:back).forEach { element in
                switch element {
                case .move(let a): if p.isEmpty { p.move(to:a) }
                case .line(let a): p.addLine(to:a)
                case .quadCurve(let a,let b): p.addQuadCurve(to:a,control:b)
                default: break
                }
            }
        }
        p.closeSubpath()
        return p
    }

    func finish(_ g: inout GraphicsContext, thickness: CGFloat, light: CGFloat = 0) {
        let silhouette = outline
        let foot = silhouette.offsetBy(dx: 0, dy: thickness)
        let a = pt(r.minX, r.minY), b = pt(r.minX, r.maxY)
        g.wash(foot,[0x180807,0x190909,0x3d140f,0x702b19,0x260905],
               pt(r.minX,r.maxY-2),pt(r.minX,r.maxY+thickness))
        var face = g
        face.clip(to: silhouette)
        let woods = [0x50201a,0x401315,0x501816,0x461615,0x59201a,0x411413,0x50191a]
        let base = woods[seed % woods.count]
        face.wash(silhouette,[0xc66d3e,0x823a25,base,base,base,base,0x662012,0xb6582a],a,b)
        grain(&face)
        let gloss = Gradient(stops:[
            .init(color:.clear,location:0),
            .init(color:Color(hex:0xffb685).opacity(0.12),location:0.13),
            .init(color:.clear,location:0.29),
            .init(color:Color(hex:0x190006).opacity(0.16),location:0.68),
            .init(color:.clear,location:0.90)])
        face.fill(silhouette,with:.linearGradient(gloss,startPoint:a,
                  endPoint:pt(a.x + min(12,r.width*0.05),b.y)))
        let edge = min(7.5, r.width*0.105)
        for right in [false,true] {
            let x = right ? r.maxX : r.minX
            let colors = right ? [0x1e0606,0x40100b] : [0xe79b5a,0x852f18]
            let gradient = Gradient(colors:[Color(hex:colors[0]),Color(hex:colors[1]).opacity(0.53),.clear])
            face.fill(silhouette,with:.linearGradient(gradient,startPoint:pt(x,0),endPoint:pt(x+(right ? -edge : edge),0)))
        }
        if let field { face.clip(to: field, options: .inverse) }
        let rim = Gradient(colors:[Color(hex:0xffcd88),Color(hex:0xc3673f),Color(hex:0x773220),
                                    Color(hex:0x481009),Color(hex:0xd5824c)])
        face.stroke(silhouette,with:.linearGradient(rim,startPoint:a,endPoint:b),lineWidth:3.2)
        let polish = Gradient(colors:[Color(hex:0xffdfa7).opacity(0.72),.clear,Color(hex:0xffc77c).opacity(0.42),.clear])
        face.stroke(silhouette,with:.linearGradient(polish,startPoint:a,endPoint:pt(r.maxX,r.midY)),lineWidth:1.4)
        if light > 0 {
            face.line(silhouette,0xff9317,8,0.30*light)
            face.line(silhouette,0xffcb55,3,0.9*light)
        }
    }

    func grain(_ g: inout GraphicsContext) {
        // Broad, tapering bands of heartwood. The cut changes between keys.
        let count = max(3, Int(r.width/10))
        let step = r.width/CGFloat(count)
        let phase = CGFloat(seed)*2.73
        for n in -1...count {
            let k = CGFloat(n)
            let x = r.minX + (k + 0.42 + 0.23*sin(k*7.8 + phase))*step
            let tilt = 4.7*sin(phase+0.3*k+1)
            let bend = 8.5*cos(phase*1.65+k*0.71)
            let weight = step*(0.27 + 0.18*sin(k*2.6 + phase))
            let head = pt(x-tilt, r.minY-2)
            let end = pt(x+tilt,r.maxY+2)
            let belly = pt(x+bend,r.minY+r.height*0.35)
            let tail = pt(x-bend*0.6,r.maxY-r.height*0.22)
            var p = Path()
            p.move(to:head)
            p.addCurve(to:end,control1:belly,control2:tail)
            let amber = n.isMultiple(of:3)
            g.line(p,amber ? 0xf1964f : 0x210304, 0.85, amber ? 0.08 : 0.23)
            p.addCurve(to:pt(head.x+weight*0.32,head.y),
                       control1:pt(tail.x+weight,tail.y),control2:pt(belly.x+weight*1.3,belly.y))
            p.closeSubpath()
            g.wash(p, amber ? [0xf49345,0xa24a29,0xffaa65] : [0x290607,0x1e0103,0x380508],
                   head,end,alpha:amber ? 0.13 : 0.23)
        }
        // Nested grain turns back on itself where the growth rings surface.
        for j in 0...Int(r.width/83) {
            let x = r.minX + (CGFloat(j) + 0.48 + 0.16*cos(phase+CGFloat(j)))*min(83,r.width)
            let h = r.height * (j.isMultiple(of:2) ? 1 : -1)
            let y = h > 0 ? r.minY : r.maxY
            let slant = 8*sin(phase+1+CGFloat(j))
            for k: CGFloat in [0,1,2] {
                let span = 13 - k*4.6
                let tip = pt(x+slant,y+h*(0.21+0.15*k))
                var vein = Path()
                vein.move(to:pt(x-span,y+h))
                vein.addCurve(to:tip,control1:pt(x-span*0.4,y+h*0.7),
                              control2:pt(tip.x-span*0.36,tip.y))
                vein.addCurve(to:pt(x+span,y+h), control1:pt(tip.x+span*0.5,tip.y),
                              control2:pt(x+span*0.4,y+h*0.8))
                g.line(vein,0x260207,1.2+0.5*k,0.26)
                g.line(vein.offsetBy(dx:1.25,dy:0),0xffa154,0.75,0.11)
            }
        }
    }

    func resonance(_ g: inout GraphicsContext, _ time: Double) {
        guard time > 0 && time < Strike.duration else { return }
        var glaze = g
        glaze.clip(to:outline)
        if let field { glaze.clip(to: field, options: .inverse) }
        var reflection = glaze
        let heart = Rosewood(r:r.insetBy(dx:2.75,dy:6.5),seed:seed,
                             topFlex:topFlex,lowFlex:lowFlex)
        reflection.clip(to:heart.outline, options:.inverse)
        for echo in [false,true] {
            let wave = Strike.wave(time,echo:echo)
            guard wave.light > 0 else { continue }
            // The echo catches the inner lip, leaving a shadow between waves.
            let inner = r.insetBy(dx:1.75,dy:3.5)
            let contour = echo ? Rosewood(r:inner,seed:seed,topFlex:topFlex,lowFlex:lowFlex) : self
            for left in [false,true] {
                for upper in [false,true] {
                    let line = contour.limb(left,upper)
                    let head = line.trimmedPath(from:max(0,wave.reach-0.16),to:wave.reach)
                    let strength = wave.light * (0.94 + 0.06*cos(time*21 + (left ? 0 : 1.5)))
                    if let center = head.currentPoint {
                        let spread = min(38,max(13,r.width*0.23))
                        let aura = Gradient(colors:[Color(hex:0xffdf76).opacity(0.84*strength),
                                                    Color(hex:0xffa217).opacity(0.48*strength),.clear])
                        reflection.fill(oval(center,spread,spread),with:
                            .radialGradient(aura,center:center,startRadius:0,endRadius:spread))
                    }
                    for band in 1...4 {
                        let distance = CGFloat(band)*0.225
                        let tail = line.trimmedPath(from:max(0,wave.reach-distance),to:wave.reach)
                        glaze.line(tail,0xff8a07,echo ? 5 : 9,0.14*strength)
                        glaze.line(tail,0xffbc2c,echo ? 1.75 : 4,0.44*strength)
                    }
                    glaze.line(head,0xffde72,echo ? 3.0 : 6,0.5*strength)
                    glaze.line(head,0xffef9e,echo ? 1.6 : 3,strength)
                }
            }
        }
    }
}
