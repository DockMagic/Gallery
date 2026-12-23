import SwiftUI

struct Grain {
    var n: UInt64
    mutating func next()->Double {
        n = n &* 6364136223846793005 &+ 1442695040888963407
        return Double(n >> 32)/4294967296
    }
}
func ink(_ h:Int, _ a:Double=1)->CGColor {
    CGColor(red:Double(h>>16)/255,green:Double(h>>8&255)/255,blue:Double(h&255)/255,alpha:a)
}
func wash(_ g:CGContext,_ rect:CGRect,_ colors:[Int]) {
    if let grad=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors.map{ink($0)} as CFArray,locations:nil) {
        g.drawLinearGradient(grad,start:rect.origin,end:CGPoint(x:rect.minX,y:rect.maxY),options:[])
    }
}
struct MaterialSurface: View {
    var wood=false
    var body:some View {
        Canvas { ctx,size in
            ctx.withCGContext { g in
                var r=Grain(n:713)
                wash(g,CGRect(origin:.zero,size:size),wood ? [0x61331e,0xab6537,0x794024,0x99562d,0x562b1b] : [0xfff6de,0xf7eccf,0xf0dfbb])
                if wood {
                    for _ in 0..<1600 {
                        let y=r.next()*size.height, x=r.next()*size.width*1.6-size.width*0.6
                        g.setStrokeColor(ink(r.next()<0.5 ? 0x2a1108:0xffc37e,r.next()*0.24))
                        g.setLineWidth(0.25+r.next()*1.6)
                        g.move(to:CGPoint(x:x,y:y))
                        g.addCurve(to:CGPoint(x:x+450,y:y+3),control1:CGPoint(x:x+150,y:y-8*r.next()),control2:CGPoint(x:x+320,y:y+6*r.next()))
                        g.strokePath()
                    }
                }
                for _ in 0..<Int(size.width*size.height*0.19) {
                    g.setFillColor(ink(r.next()<0.5 ? 0x522909:0xffffff,r.next()*0.17))
                    g.fill(CGRect(x:r.next()*size.width,y:r.next()*size.height,width:0.4+r.next(),height:0.7))
                }
            }
        }.drawingGroup()
    }
}
struct Pattern: View, Animatable {
    var sheet:Sheet
    var selected:Int?=nil
    var tile=false
    var swivel:Swivel
    var reduce:Bool
    var tick:Double
    var hover:Double
    var progress:Double
    var animatableData:AnimatablePair<Double,AnimatablePair<Double,Double>> {
        get { .init(tick,.init(hover,progress)) }
        set { tick=newValue.first; hover=newValue.second.first; progress=newValue.second.second }
    }
    var body:some View {
        Canvas { ctx,size in draw(&ctx,size) }
    }
    func draw(_ ctx:inout GraphicsContext,_ size:CGSize) {
            let scale:Double=max(0.001,min(Double(size.width)/560,Double(size.height)/354))
            let sx=max(0.001,Double(size.width)/560)
            let sy=max(0.001,Double(size.height)/354)
            let factor:Double=tile ? (scale<0.1 ? 1:0.86):1
            let bars=sheet.bars
            let field=Field(bars)
            ctx.translateBy(x:size.width/2,y:size.height/2)
            ctx.scaleBy(x:sx,y:sy)
            ctx.translateBy(x:-280,y:-177)
            for b in bars {
                var layer=ctx
                layer.translateBy(x:b.x,y:b.y)
                layer.rotate(by:.radians(b.angle))
                layer.scaleBy(x:factor,y:factor)
                layer.opacity=tile ? (size.width<120 ? 0.55:0.4):0.36
                layer.addFilter(.blur(radius:tile ? max(0.38,scale*2):2.1))
                layer.drawLayer { under in
                    under.withCGContext { g in
                        let frame=CGRect(x:-59,y:-17,width:118,height:34)
                        g.addPath(CGPath(roundedRect:frame,cornerWidth:4,cornerHeight:4,transform:nil))
                        g.clip()
                        wash(g,frame,[0x494e55,0x929aa1,0x4e535b])
                        g.clip(to:CGRect(x:-59,y:-17,width:59,height:34))
                        wash(g,frame,[0x920c02,0xe11d0c,0x9a0600])
                    }
                }
                if !tile {
                    var stamp=ctx
                    stamp.translateBy(x:b.x,y:b.y)
                    stamp.rotate(by:.radians(b.angle))
                    stamp.opacity=0.44
                    stamp.addFilter(.blur(radius:0.65))
                    for sign in [-1.0,1.0] {
                        stamp.draw(Text(sign<0 ? "N":"S").font(.system(size:21,weight:.heavy)).foregroundColor(.black),at:CGPoint(x:sign*26,y:0))
                    }
                }
            }
            ctx.withCGContext { g in sprinkle(g,size,scale,factor,bars,field) }
            if let i=selected, bars.indices.contains(i) {
                let b=bars[i]
                ctx.translateBy(x:b.x,y:b.y)
                ctx.rotate(by:.radians(b.angle))
                let rim=Path(roundedRect:CGRect(x:-63,y:-21,width:126,height:42),cornerRadius:6)
                ctx.stroke(rim,with:.color(.white.opacity(0.82)),lineWidth:3.6)
                ctx.stroke(rim,with:.color(brown),lineWidth:1.8)
            }
    }
    func sprinkle(_ g:CGContext,_ size:CGSize,_ scale:Double,_ factor:Double,_ bars:[Bar],_ field:Field) {
                let w:Double=560-8
                let h:Double=354-8
                let bounds=CGRect(x:280-w/2,y:177-h/2,width:w,height:h)
                if sheet.lines {
                    g.saveGState()
                    for b in bars {
                        g.beginPath()
                        g.addRect(bounds)
                        var t=CGAffineTransform(translationX:b.x,y:b.y).rotated(by:b.angle).scaledBy(x:factor,y:factor)
                        g.addPath(CGPath(rect:CGRect(x:-59,y:-17,width:118,height:34),transform:&t))
                        g.clip(using:.evenOdd)
                    }
                    g.setStrokeColor(ink(0x116378,tile ? 0.55:0.88));g.setLineWidth(tile ? 0.65/scale:1.7)
                    for (q,s) in field.poles where s>0 {
                        let rays=tile ? 6:12
                        for i in 0..<rays {
                            let a=Double(i)*Double.pi*2/Double(rays)
                            var p=CGPoint(x:q.x+4*cos(a),y:q.y+4*sin(a))
                            g.move(to:p)
                            for _ in 0..<500 {
                                let v=field.value(p), d=hypot(v.x,v.y)
                                if d<1e-12 { break }
                                p.x += 3*v.x/d; p.y += 3*v.y/d
                                if !bounds.contains(p) || field.poles.contains(where:{hypot($0.0.x-p.x,$0.0.y-p.y)<3}) { break }
                                g.addLine(to:p)
                            }
                        }
                    }
                    g.strokePath()
                    g.restoreGState()
                }
                let lift=reduce ? 0:sin(progress * .pi)
                let stir=reduce ? 0:sin(hover * .pi)*sin(hover * 3 * .pi)
                let small=tile && size.width<120
                let unit:Double=tile ? max(1,(small ? 0.36:0.71)/scale):1
                let paths=(0..<6).map{ _ in CGMutablePath() }
                let area=Double(size.width*size.height)
                let sparse=small && !bars.isEmpty
                let count=tile ? min(Bed.count,max(sparse ? 9:26,Int(area/(sparse ? 63:20)))):Bed.count
                let now=ProcessInfo.processInfo.systemUptime
                let t=reduce || tick==swivel.since ? 1:swivel.fraction(now)
                if sparse {
                    let old=Field(swivel.start.bars)
                    let tiny=size.width<55
                    let angles:[Double]=tiny ? [-120,-86,86,120]:[-124,-98,-67,67,98,124]
                    var index=0
                    let stride=max(2,Int(((tiny ? 1.85:3.05)/scale/2).rounded()))
                    field.traces(bars,angles:angles) { p,direction,travel in
                        guard Int(travel/2)%stride==0 else { return }
                        index+=1
                        var a=direction
                        if t<1 {
                            let v=old.value(p)
                            let initial:Double=v == .zero ? Double(index)*2.4:atan2(v.y,v.x)
                            a=initial+(direction-initial).remainder(dividingBy:.pi)*t
                        }
                        let close=field.poles.contains{hypot($0.0.x-p.x,$0.0.y-p.y)<78}
                        let twitch=close ? stir:0
                        a += 1.8*lift+twitch*(index%2==0 ? 1.18 : -1.18)
                        let shift=2.2*twitch/scale
                        let x=p.x+shift*cos(a)
                        let y=p.y+shift*sin(a)-lift*(16+Double(index%24))*sqrt(unit)
                        let half=(2.5+Double(index%4)*0.25)*unit*(tiny ? 0.65:1)
                        let dx=half*cos(a), dy=half*sin(a)
                        let start=CGPoint(x:x-dx,y:y-dy), end=CGPoint(x:x+dx,y:y+dy)
                        guard bounds.contains(start),bounds.contains(end) else { return }
                        let path=paths[close ? 5 : 1]
                        path.move(to:start)
                        path.addLine(to:end)
                    }
                }
                for j in 0..<count {
                    let target=swivel.end.grains[j]
                    let grain=t==1 ? target:swivel.start.grains[j].toward(target,t)
                    var p=grain.p
                    var a=grain.angle+lift*1.8
                    if stir != 0 && field.poles.contains(where:{ hypot($0.0.x-p.x,$0.0.y-p.y)<78 }) {
                        a += stir*(j%2==0 ? 1.18 : -1.18)
                        p.x += 2.2*stir*cos(a)/scale
                        p.y += 2.2*stir*sin(a)/scale
                    }
                    p.y -= lift*(14+Double(j%27))*sqrt(unit)
                    p.x += lift*Double(j%33-16)
                    let power=grain.strength
                    let len=tile ? (3.4+grain.length*0.72)*unit:grain.length*(0.57+1.64*min(1,power))
                    let dx=cos(a)*len, dy=sin(a)*len
                    let group=tile ? (sparse ? 0:j%6):min(5,Int(power*5+Double(j%3)*0.3))
                    let path=paths[group]
                    let x=min(bounds.maxX-abs(dx)/2,max(bounds.minX+abs(dx)/2,p.x))
                    let y=min(bounds.maxY-abs(dy)/2,max(bounds.minY+abs(dy)/2,p.y))
                    path.move(to:CGPoint(x:x-dx/2,y:y-dy/2))
                    path.addLine(to:CGPoint(x:x+dx/2,y:y+dy/2))
                }
                g.setLineCap(.round)
                for (i,path) in paths.enumerated() {
                    let width=tile ? (0.65+Double(i%3)*0.34)*unit : [0.53,0.84,1.1,1.31,1.52,1.95][i]
                    g.saveGState(); g.translateBy(x:0.45,y:0.8)
                    g.setStrokeColor(ink(0x573312,tile ? 0.22:0.12+Double(i)*0.05));g.setLineWidth(width+0.45);g.addPath(path);g.strokePath();g.restoreGState()
                    let shade=[0x49433a,0x242322,0x171817,0x161513,0x252323,0x141414][i]
                    g.setStrokeColor(ink(shade,tile ? 1:min(1,0.65+Double(i)*0.15)))
                    g.setLineWidth(width);g.addPath(path);g.strokePath()
                }
    }
}
