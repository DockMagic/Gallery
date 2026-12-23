import DockMagicKit
import SwiftUI

private func ink(_ n:Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct CapizPanesSkin: DockSkin {
    let id = "capiz-panes"
    let name = "Capiz Panes"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: ink(0xffab32).opacity(0.09),
                   text: ink(0x321708), secondaryText: ink(0x563118), separator: ink(0x754317))
    }
    var shell: SkinShell { SkinShell(material:false, cornerRadius:10) }
    func background(_ c:SkinContext) -> some View { Lantern(c:c) }
}

private typealias P = CGPoint
private func mix(_ a:P,_ b:P,_ f:CGFloat)->P {
    P(x:a.x+(b.x-a.x)*f,y:a.y+(b.y-a.y)*f)
}
private func noise(_ i:Int)->CGFloat {
    let v = sin(Double(i)*78.233+7.12)*43758.545
    return v-floor(v)
}
private func polygon(_ points:[P])->Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}
private let brass = ink(0x704019)
private let glint = ink(0xffed97)
private func wire(_ g:inout GraphicsContext,_ p:Path,_ w:CGFloat) {
    g.stroke(p,with:.color(brass),style:StrokeStyle(lineWidth:w,lineJoin:.round))
    g.stroke(p.offsetBy(dx:-0.14,dy:-0.18),with:.color(glint),lineWidth:w*0.35)
}

private func shellwork(_ g:inout GraphicsContext,_ size:CGSize,_ unit:CGFloat) {
    let t = unit*0.28
    func point(_ x:Int,_ y:Int)->P {
        let i = x*173+y*29
        return P(x:(CGFloat(x)+noise(i)*0.64-0.32)*t*1.16,
                 y:(CGFloat(y)+noise(i+5)*0.55-0.27)*t)
    }
    let hues = [0xe8b77c,0x88bdb3,0xf2a88a,0xda9f53,0xcd94a1,0xffce78]
    for j in -1...Int(size.height/t)+1 {
        for i in -1...Int(size.width/t)+1 {
            let a=point(i,j), b=point(i+1,j), d=point(i,j+1), e=point(i+1,j+1)
            let p=polygon([a,b,e,d])
            let n=noise(71*i+j)
            let hue=ink(hues[Int(n*6)])
            g.fill(p,with:.linearGradient(Gradient(colors:[hue,ink(0xfff9d9).opacity(0.93),ink(0xffe8b6),hue]),startPoint:n<0.5 ? a:b,endPoint:n<0.5 ? e:d))
            for f in [0.19,0.34,0.65] {
                let l=mix(a,d,f), r=mix(b,e,f*0.77)
                var line=Path()
                line.move(to:l)
                line.addQuadCurve(to:r,control:mix(mix(l,r,0.5),e,0.35*n))
                g.stroke(line,with:.color(.white.opacity(0.53)),lineWidth:0.6)
            }
            wire(&g,p,0.87)
        }
    }
    wire(&g,Path(roundedRect:CGRect(origin:.zero,size:size).insetBy(dx:0.8,dy:0.8),cornerRadius:9),1.65)
}

struct Ring {
    struct Chip {
        let path:Path
        let start,end:CGPoint
        let tint:Int
    }
    let outer,inner:Path
    let chips:[Chip]
    init(_ rect:CGRect, side:Bool, seed:Int) {
        let u=min(rect.width,rect.height)
        let depth=min(9,u*(side ? 0.113:0.11))
        let reach=side ? depth : (rect.width < 1.4*u ? depth : min(2.55,depth))
        let r=rect.insetBy(dx:side ? 0:-min(2.05,reach),dy:0.65)
        func corners(_ q:CGRect,_ k:CGFloat)->[P] {
            let a=q.minX,b=q.maxX,l=q.minY,h=q.maxY
            return [P(x:a+k,y:l),P(x:b-k,y:l),P(x:b,y:l+k),P(x:b,y:h-k),
                    P(x:b-k,y:h),P(x:a+k,y:h),P(x:a,y:h-k),P(x:a,y:l+k)]
        }
        let cut=u*0.216
        let outside=corners(r,cut)
        let inside=corners(r.insetBy(dx:reach,dy:depth),cut*(side ? 0.62:0.55))
        outer=polygon(outside)
        inner=polygon(inside)
        var parts=[Chip]()
        for i in 0..<8 {
            let j=(i+1)%8
            let a=outside[i],b=outside[j],d=inside[i],e=inside[j]
            let length=hypot(a.x-b.x,a.y-b.y)
            let count=i%2==1 ? 2:max(1,Int((length/(depth*2.15)).rounded()))
            var x=a,y=d
            for k in 1...count {
                let s=seed*83+i*37+k
                let offset=k==count ? 0:(noise(s)-0.5)*0.55
                let next=mix(a,b,(CGFloat(k)+offset)/CGFloat(count))
                let back=mix(d,e,(CGFloat(k)-offset*0.8)/CGFloat(count))
                parts.append(Chip(path:polygon([x,next,back,y]),start:x,end:back,tint:Int(noise(s+700)*6)))
                x=next
                y=back
            }
        }
        chips=parts
    }
    static func light(_ k:Int,_ count:Int,_ phase:Double)->Double {
        let age=(phase-Double(k)/Double(count)+1).truncatingRemainder(dividingBy:1)
        return max(0,1-age/0.31,1-(1-age)/0.045)
    }
    func draw(_ g:inout GraphicsContext) {
        var shadow=g
        shadow.addFilter(.shadow(color:ink(0x592100).opacity(0.84),radius:1.6,y:1.25))
        shadow.fill(outer,with:.color(brass))
        let shades=[0xab1918,0x08704b,0xd87902,0x00785e,0xc12a19,0xda8405]
        let lights=[0xff9270,0x93efae,0xffeb86,0x62e6bc,0xff8463,0xffdb58]
        for chip in chips {
            let i=chip.tint
            let ramp=Gradient(colors:[ink(shades[i]),ink(lights[i]),ink(shades[i])])
            g.fill(chip.path,with:.linearGradient(ramp,startPoint:chip.start,endPoint:chip.end))
            wire(&g,chip.path,0.86)
        }
        let r=inner.boundingRect
        let milk=Gradient(colors:[ink(0xebccb0),ink(0xfff7df),ink(0xfffdf1),ink(0xfff6e5),ink(0xdce5d3)])
        g.fill(inner,with:.linearGradient(milk,startPoint:P(x:r.midX-2,y:r.minY),endPoint:P(x:r.midX+2,y:r.maxY)))
        var inset=g
        inset.clip(to:inner)
        // Thin, uneven growth bands catch light along the cut shell.
        for i in 0..<7 {
            let x=r.minX+r.width*noise(i+35)
            var arc=Path()
            arc.move(to:P(x:x,y:r.minY))
            arc.addQuadCurve(to:P(x:x-r.height*0.55,y:r.maxY),
                             control:P(x:x+r.height*(noise(i)-0.35),y:r.midY))
            inset.stroke(arc,with:.color(.white.opacity(0.22)),lineWidth:0.5+2*noise(i+6))
        }
        inset.stroke(inner,with:.color(brass.opacity(0.16)),lineWidth:3.5)
        wire(&g,inner,1.35)
        wire(&g,outer,1.4)
    }
    func glow(_ g:inout GraphicsContext,_ phase:Double,_ down:Bool) {
        g.fill(inner,with:.color(ink(down ? 0xff9822:0xffb314).opacity(down ? 0.64:0.48)))
        for (k,chip) in chips.enumerated() {
            let f=down ? 0.88:Self.light(k,chips.count,phase)
            if f>0 {
                g.fill(chip.path,with:.color(ink(f>0.91 ? 0xfffee2:0xffd000).opacity(min(1,f*1.35))))
                wire(&g,chip.path,0.8)
                if f>0.65 {
                    let p=chip.end
                    let radius=min(inner.boundingRect.width,inner.boundingRect.height)*0.55
                    g.fill(inner,with:.radialGradient(Gradient(colors:[glint.opacity(f*0.65),glint.opacity(0)]),center:p,startRadius:0,endRadius:radius))
                }
            }
        }
        if down { g.stroke(inner,with:.color(brass),lineWidth:2) }
    }
}

private struct Lantern:View {
    let c:SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let side=c.edge != .bottom
        let unit=max(20,min(90,min(c.size.width,c.size.height)))
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                shellwork(&g,s,unit)
                for r in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                    g.fill(Path(roundedRect:r,cornerRadius:5),with:.color(ink(0xfff4d3).opacity(0.78)))
                }
                for (i,r) in c.tiles.enumerated() {
                    Ring(r,side:side,seed:i).draw(&g)
                }
            }
            if let i=c.pressedIndex ?? c.hoveredIndex,c.tiles.indices.contains(i) {
                let r=c.tiles[i]
                let ring=Ring(r.offsetBy(dx:3-r.minX,dy:-r.minY),side:side,seed:i)
                Chase(c:c,ring:ring,fixed:c.isPreview || reduced || c.pressedIndex != nil)
                    .frame(width:r.width+6,height:r.height)
                    .offset(x:r.minX-3,y:r.minY).id(i)
            }
        }
    }
}

private struct Chase:View {
    let c:SkinContext
    let ring:Ring
    let fixed:Bool
    @State private var start:Double?
    var body:some View {
        if fixed {
            Canvas { g,_ in ring.glow(&g,0.5,c.pressedIndex != nil) }
        } else {
            DMAnimation(c,fps:10) { t in
                let elapsed=t-(start ?? t)
                let period=max(4.8,Double(ring.chips.count)*0.19)
                Canvas { g,_ in ring.glow(&g,(elapsed/period).truncatingRemainder(dividingBy:1),false) }
                    .onAppear { start=t }
            }
        }
    }
}
