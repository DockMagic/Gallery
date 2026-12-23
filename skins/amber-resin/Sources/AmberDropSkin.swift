import DockMagicKit
import SwiftUI

func amber(_ v:Int) -> Color {
    Color(red:Double(v>>16)/255,green:Double((v>>8)&255)/255,blue:Double(v&255)/255)
}

struct AmberDropSkin: DockSkin {
    let id = "amber-drop"
    let name = "Amber Drop"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette:.mocha, hover:.clear, pressed:.clear, selected:.clear,
                   text:amber(0xfff4d6),secondaryText:amber(0xffdeb0),separator:amber(0xffdf9d))
    }
    func background(_ c: SkinContext) -> some View { Resin(c:c) }
}

func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y) }
func oval(_ p:CGPoint,_ r:CGFloat)->Path {
    Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
}
func wash(_ p:CGPoint,_ r:CGFloat,_ color:Int,_ alpha:Double)->GraphicsContext.Shading {
    .radialGradient(Gradient(colors:[amber(color).opacity(alpha),amber(color).opacity(0)]),center:p,startRadius:0,endRadius:r)
}
func band(_ r:CGRect,_ colors:[Int],_ tilt:CGFloat=0)->GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors.map(amber)),startPoint:point(r.midX-tilt,r.minY),endPoint:point(r.midX+tilt,r.maxY))
}
func rough(_ size:CGSize)->Path {
    let a=size.width/2, b=size.height/2
    let radius=min(21,min(a,b)*0.68)
    let perimeter=4*(a+b-2*radius)+2*CGFloat.pi*radius
    let turns=max(1,(perimeter/33).rounded())
    var path=Path()
    func put(_ x:CGFloat,_ y:CGFloat,_ t:CGFloat) {
        let angle=t*2*CGFloat.pi/perimeter
        let d=1.55+1.28*sin(angle*turns+0.56*sin(angle*(turns*0.45).rounded()))
        let p=point(a+x*(1-d/a),b+y*(1-d/b))
        if path.isEmpty {path.move(to:p)} else {path.addLine(to:p)}
    }
    var t:CGFloat=0
    for j in 0..<4 {
        let ang=CGFloat(j)*(.pi/2)
        let x=(j==0 || j==3 ? 1.0 : -1.0)*(a-radius)
        let y=(j<2 ? 1.0 : -1.0)*(b-radius)
        for i in 0..<16 {
            let u=ang+CGFloat(i)*(.pi/32)
            put(x+radius*cos(u),y+radius*sin(u),t)
            t += radius * .pi/32
        }
        let n=max(1,Int(j%2==0 ? abs(x):abs(y)))
        for i in 0..<n {
            let f=1-2*CGFloat(i)/CGFloat(n)
            put(j%2==0 ? x*f:x+radius*(-sin(ang)),j%2==0 ? y+radius*cos(ang):y*f,t)
            t += 2*abs(j%2==0 ? x:y)/CGFloat(n)
        }
    }
    path.closeSubpath()
    return path
}

struct Stone {
    let r:CGRect
    let side:Bool
    let i:Int
    let hot:Bool
    let down:Bool
    let button:Bool
    var outer:CGRect {
        let dx:CGFloat=button ? 0 : side ? -2.2:0
        let dy:CGFloat=button ? 0 : side ? -1.4:-0.6
        return r.insetBy(dx:-dx,dy:-dy)
    }
    var radius:CGFloat {button ? min(r.width,r.height)*0.45:min(side ? 19:16,min(r.width,r.height)*0.285)}
    func shape(_ d:CGFloat)->Path {
        Path(roundedRect:outer.insetBy(dx:d,dy:d),cornerRadius:max(0,radius-d))
    }
    var face:Path {
        let dx:CGFloat=button ? 1.45 : side ? 4.7:(r.width>100 ? 2.25:4.7)
        let dy:CGFloat=button ? 1.45 : side ? 3.2:4.9
        return Path(roundedRect:outer.insetBy(dx:dx,dy:dy),cornerRadius:max(2,radius-dy))
    }
    var ring:Path {
        var p=shape(1.45)
        p.addPath(face)
        return p
    }
    // Diagonal shoulders have space on both sides of the silver lip.
    var discs:[(CGPoint,CGFloat)] {
        guard !button else {return []}
        let o=outer
        let d=radius*0.23
        let x=d-(side ? 0 : r.width>100 ? 2.65:0)
        let y=d-(side ? 1.15:0)
        let flip=(i/3)%2==1
        let a=point(o.minX+x, flip ? o.maxY-y:o.minY+y)
        let b=point(o.maxX-x, flip ? o.minY+y:o.maxY-y)
        return [(a,4.55+0.58*CGFloat(i%3)),(b,5.35-0.65*CGFloat(i%2))]
    }
    var burst:CGPoint {discs.first?.0 ?? point(r.midX,r.midY)}
    func draw(_ g:inout GraphicsContext) {
        let o=outer
        g.fill(shape(-0.8),with:.color(amber(0x471402)))
        g.fill(shape(0),with:band(o,[0xe8dcc5,0xafb7c1,0x555464,0xe4e3df,0x867e75],2))
        if button {
            g.fill(shape(0),with:band(o,hot ? [0xffffbe,0xff8300,0xfffa72]:[0xffcd60,0x752300,0xff9300]))
            g.fill(face,with:.color(amber(down ? 0x2a0900:0x531600)))
            return
        }
        g.fill(shape(1.55),with:band(o,down ? [0x5e1700,0xf66a00,0xffc951] : hot ? [0xffe260,0xffae07,0xffd22d,0xffec67,0xffbd00]:[0xffb934,0xb44000,0x822000,0xf65a00,0xffb312]))
        let mid=point(o.midX,o.midY)
        let inner=shape(2)
        for j in 0...Int(o.width/39) {
            let x=o.minX+13+CGFloat(j)*39+9*sin(CGFloat(i*8+j))
            let y=j%2==0 ? o.maxY:o.minY
            g.fill(inner,with:wash(point(x,y),21,hot ? 0xffb620:0xffbb00,0.78))
        }
        do {
            var rim=g
            rim.clip(to:ring,style:FillStyle(eoFill:true))
            // Flow lines curl from the rough shoulder into the polished lip.
            for j in 0...Int(o.width/24) {
                let a=CGFloat(j*17+i*29)
                let x=o.minX+14+CGFloat(j)*24+8*cos(a)
                let y=(sin(a)>0 ? o.minY:o.maxY)
                let d:CGFloat=y==o.minY ? 1:-1
                var vein=Path()
                vein.move(to:point(x-20,y-d*3))
                vein.addQuadCurve(to:point(x+18,y+9*d),control:point(x+6,y+2*d))
                vein.addQuadCurve(to:point(x-20,y-d*3),control:point(x+4,y-5*d))
                var joint=g
                joint.clip(to:shape(-1.1))
                joint.fill(vein,with:wash(point(x,y),19,hot ? 0xffb82e:0xffc51d,0.86))
                rim.fill(oval(point(x,y+4*d),16),with:wash(point(x,y+4*d),11+5*cos(a),hot ? 0xff9200:0x8a1700,0.8))
            }
            let x=o.minX+radius
            let y=o.minY+2
            var reflection=Path()
            reflection.move(to:point(x-10,y+6))
            reflection.addQuadCurve(to:point(x+o.width*0.45,y+1),control:point(x-7,y-3))
            reflection.addQuadCurve(to:point(x-10,y+6),control:point(x,y+3))
            rim.fill(reflection,with:.color(amber(0xffe498).opacity(0.72)))
        }
        for (p,radius) in discs { fracture(&g,p,radius) }
        g.fill(face,with:band(o,[0x8e3904,0x5b1b01,0x4a1200,0x671b00,0xba4800]))
        if hot {
            for (index,p) in glints.enumerated() where index>=2 {
                if index%2==0 {
                    bubble(&g,p,1.96)
                } else {
                    g.fill(oval(p,1.55),with:.color(amber(0xf59400)))
                }
            }
        }
        if hot && !down {
            // Stretch the pool of transmitted light to follow the dome.
            var sun=g
            sun.clip(to:face)
            sun.translateBy(x:o.midX,y:face.boundingRect.maxY)
            sun.scaleBy(x:o.width*0.66,y:o.height*0.52)
            let honey=Gradient(stops:[
                .init(color:amber(0xffca26).opacity(0.94),location:0),
                .init(color:amber(0xff9800).opacity(0.84),location:0.36),
                .init(color:amber(0xff7700).opacity(0.39),location:0.66),
                .init(color:amber(0xff7300).opacity(0),location:1)])
            sun.fill(oval(.zero,1),with:.radialGradient(honey,center:.zero,startRadius:0,endRadius:1))
        } else {
            g.fill(face,with:wash(point(mid.x,o.maxY+10),o.height*0.64,0xff6900,0.19))
        }
    }
    func fracture(_ g:inout GraphicsContext,_ p:CGPoint,_ size:CGFloat) {
        var k=g
        k.translateBy(x:p.x,y:p.y)
        k.rotate(by:.degrees(Double(i)*57+24))
        let disk=oval(.zero,size-0.35)
        k.opacity=0.83
        k.fill(disk,with:band(disk.boundingRect,[0x963301,0xffb62b,0xffde71,0xe76b00],1))
        k.stroke(disk,with:band(disk.boundingRect,[0x601900,0xa94400,0xffed97]),lineWidth:0.7)
        for j in 0..<16 {
            let a=CGFloat(j)*CGFloat.pi/8+0.085*sin(CGFloat(j)*13)
            let length=size*(0.54+0.36*sin(a*7+size))
            var crack=Path()
            crack.move(to:point((size-0.6)*cos(a),(size-0.6)*sin(a)))
            crack.addLine(to:point(length*cos(a+0.13),length*sin(a+0.13)))
            crack.addLine(to:point(length*0.68*cos(a),length*0.68*sin(a)))
            k.stroke(crack,with:.color(amber(j%3==0 ? 0xfff2b4:0x671d00)),lineWidth:0.57)
        }
    }
}

func bubble(_ g:inout GraphicsContext,_ p:CGPoint,_ radius:CGFloat) {
    let path=oval(p,radius*0.83)
    g.stroke(path,with:band(path.boundingRect,[0x511501,0x8a3000,0xffeb87]),lineWidth:radius*0.36)
    g.fill(oval(point(p.x-radius*0.36,p.y-radius*0.4),radius*0.31),with:.color(amber(0xffefac)))
}

func phase(_ time:Double,_ period:Double)->Double {
    let f=time/period
    return f-floor(f)
}
extension Stone {
    func drift(_ g:inout GraphicsContext,_ t:Double) {
        guard !button && (side || r.width<=100) else {return}
        let o=outer
        var k=g
        k.clip(to:ring,style:FillStyle(eoFill:true))
        for j in 0...1 where side || r.width<=100 {
            let u=phase(t+Double(i*11+j*22),38)
            let offset:CGFloat=3.1
            let x=j==0 ? o.minX+offset:o.maxX-offset
            let y=o.maxY-radius-(o.height-2*radius)*u
            let p=point(x,y)
            var b=k
            b.opacity=min(1,8*min(u,1-u))
            bubble(&b,p,1.45+0.18*sin(Double(i+j)))
        }
    }

    var glints:[CGPoint] {
        let o=outer
        var spots=discs.map { $0.0 }
        let length=side ? o.height:o.width
        let count=min(5,max(2,Int(length/42)))
        for end in 0...1 {
            let sign:CGFloat=end==0 ? -1:1
            let gap=2.6*sign
            if side {
                spots.append(point(o.midX+sign*6,o.midY+sign*o.height/2+gap))
            } else {
                spots.append(point(o.midX+sign*o.width/2+gap,o.midY+sign*7))
            }
            for j in 0..<count {
                let f=(Double(j)+0.5+0.17*sin(Double(i+end*3+j*8)))/Double(count)
                let u=(length-2*radius)*(f-0.5)
                if side {
                    spots.append(point(o.midX+sign*(o.width/2-1),o.midY+u))
                } else {
                    spots.append(point(o.midX+u,o.midY+sign*(o.height/2-0.7)))
                }
            }
        }
        return spots
    }

    func shine(_ g:inout GraphicsContext,_ t:Double,_ spots:[CGPoint]) {
        let o=outer
        if !down {
            let f=0.5-0.5*cos(t*2.1)
            let p=point(o.minX+o.width*f,o.midY)
            var k=g
            k.clip(to:ring,style:FillStyle(eoFill:true))
            k.fill(Path(o),with:wash(p,max(56,o.width*0.42),0xffcb26,0.5))
            for y in [o.minY+4,o.maxY-4] {
                k.fill(oval(point(p.x,y),26),with:wash(point(p.x,y),26,0xffec75,0.5))
            }
        }
        g.clip(to:face,options:.inverse)
        for (j,p) in spots.enumerated() {
            let pulse=0.5+0.5*sin(t*(2.8+0.38*cos(Double(j)))+Double(j)*2.4)
            spark(&g,p,pulse,Double(j)*0.74)
        }
    }
    func spark(_ g:inout GraphicsContext,_ p:CGPoint,_ pulse:Double,_ tilt:Double) {
        let s=2+2.5*sqrt(pulse)
        g.fill(oval(p,1.5*s),with:wash(p,1.5*s,0xffab06,0.65))
        var star=Path()
        for j in 0..<8 {
            let a=Double(j)*Double.pi/4+0.25*sin(tilt)
            let r=j%2==0 ? s:s*0.34
            let q=point(p.x+r*cos(a),p.y+r*sin(a))
            if j==0 {star.move(to:q)} else {star.addLine(to:q)}
        }
        star.closeSubpath()
        g.stroke(star,with:.color(amber(0x752300).opacity(0.92)),style:StrokeStyle(lineWidth:1.2,lineJoin:.round))
        g.fill(star,with:.color(amber(0xfff9d0).opacity(0.94+0.06*pulse)))
    }
}

struct Resin: View {
    let c:SkinContext
    var stones:[Stone] {
        let side=c.edge != .bottom
        var list=c.tiles.enumerated().map { i,r in
            Stone(r:r,side:side,i:i,hot:c.hoveredIndex==i || c.pressedIndex==i,down:c.pressedIndex==i,button:false)
        }
        func add(_ r:CGRect?,_ hot:Bool,_ down:Bool) {
            if let r { list.append(Stone(r:r,side:side,i:0,hot:hot || down,down:down,button:true)) }
        }
        add(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
        add(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
        add(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        return list
    }
    var body:some View {
        let list=stones
        let rock=rough(c.size)
        ZStack {
            Canvas { g,size in
                g.clip(to:rock)
                let side=c.edge != .bottom
                let box=CGRect(origin:.zero,size:size)
                g.fill(rock,with:band(box,[0xffb423,0x9f3000,0x501400,0xa83200,0xffac13]))
                let length=side ? size.height:size.width
                for j in 0...Int(length/29) {
                    let v=CGFloat(j)*29+12*sin(CGFloat(j*31))
                    let w=(0.5+0.47*cos(CGFloat(j*21)))
                    let p=side ? point(size.width*w,v):point(v,size.height*w)
                    g.fill(oval(p,62),with:wash(p,62,j%3==1 ? 0x541000:0xffb908,0.96))
                }
                g.stroke(rock,with:.color(amber(0x561400)),lineWidth:3)
                g.stroke(rock,with:.color(amber(0xffde72)),lineWidth:1.4)
                for s in list where s.hot {
                    for spread in [12.0,9,6,3] {
                        g.stroke(s.shape(0),with:.color(amber(0xffd321).opacity(0.39)),lineWidth:spread*2)
                    }
                    for f in [0.0,1.0] {
                        let p=side ? point(s.r.midX,s.r.minY+f*s.r.height):point(s.r.minX+f*s.r.width,s.r.midY)
                        g.fill(oval(p,57),with:wash(p,57,0xffdf38,0.98))
                    }
                }
                // A trail of air pockets follows each curl in the resin.
                func cluster(_ p:CGPoint,_ seed:Double) {
                    for j in 0..<8 {
                        let a=seed+Double(j)*2.4
                        let d=Double(j)*1.65
                        let q=point(p.x+d*cos(a),p.y+d*sin(a))
                        bubble(&g,q,0.54+1.44*pow(cos(a*3.7),2))
                    }
                }
                let cross=side ? size.width:size.height
                func at(_ u:CGFloat,_ v:CGFloat)->CGPoint {side ? point(v,u):point(u,v)}
                for j in 0...Int(length/23) {
                    let a=CGFloat(j)*15.4
                    let p=at(CGFloat(j)*23+9*cos(a),j%2==0 ? 5:cross-5)
                    var swirl=Path()
                    swirl.move(to:at(CGFloat(j)*23-22,0))
                    swirl.addQuadCurve(to:at(CGFloat(j)*23+17,cross),control:p)
                    swirl.addQuadCurve(to:at(CGFloat(j)*23-22,0),control:point(p.x+11,p.y+6))
                    g.fill(swirl,with:.color(amber(j%3==0 ? 0x601400:0xffc330).opacity(0.42)))
                    cluster(p,a)
                }
                for s in list where !s.button {
                    let u=side ? s.outer.minY-4:s.outer.minX-5
                    let v=cross*(0.31+0.38*abs(sin(Double(s.i*14))))
                    cluster(at(u,cross-v),Double(s.i))
                    if !side && s.i%2==1 {
                        s.fracture(&g,at(u,v),4.7)
                    }
                    if s.i==0 {
                        if side {
                            s.fracture(&g,at(14,16),6.7)
                            cluster(at(14,cross-17),1)
                            s.fracture(&g,at(length-19,cross-10),5)
                        } else {
                            s.fracture(&g,at(7,cross*0.64),4.5)
                            s.fracture(&g,at(length-13,cross*0.48),7)
                            cluster(at(length-12,cross*0.75),3)
                        }
                    }
                }
                for s in list {
                    s.draw(&g)
                }
                for s in list where s.hot && !s.button {
                    for n in list where !n.hot && !n.button && n.outer.intersects(s.outer.insetBy(dx:-22,dy:-22)) {
                        let p=point(min(max(n.r.midX,s.r.minX),s.r.maxX),min(max(n.r.midY,s.r.minY),s.r.maxY))
                        let edge=point(min(max(p.x,n.outer.minX),n.outer.maxX),min(max(p.y,n.outer.minY),n.outer.maxY))
                        let direction=side ? point(0,n.r.midY>p.y ? 11:-11):point(n.r.midX>p.x ? 11:-11,0)
                        let fade=Gradient(colors:[amber(0xffdf39).opacity(0.98),amber(0xffab00).opacity(0)])
                        let halo=GraphicsContext.Shading.linearGradient(fade,startPoint:edge,endPoint:point(edge.x+direction.x,edge.y+direction.y))
                        g.fill(n.ring,with:halo,style:FillStyle(eoFill:true))
                        var reflection=g
                        reflection.opacity=0.29
                        reflection.fill(n.face,with:halo)
                    }
                }
            }
            DMAnimation(c,fps:6) { time in
                Canvas { g,_ in
                    g.clip(to:rock)
                    for s in list { s.drift(&g,c.isPreview ? 0.75:time) }
                }
            }
            if let active=list.first(where: { $0.hot && !$0.button }) {
                let spots=active.glints
                DMAnimation(c,fps:30) { time in
                    Canvas { g,_ in
                        g.clip(to:rock)
                        for n in list where n.i != active.i || n.button {
                            if n.outer.intersects(active.outer.insetBy(dx:-12,dy:-12)) {
                                g.clip(to:n.button ? n.shape(0):n.face,options:.inverse)
                            }
                        }
                        if let divider=c.separator { g.clip(to:Path(divider),options:.inverse) }
                        active.shine(&g,c.isPreview ? 0.75:time,spots)
                    }
                }
            }
        }
    }
}
