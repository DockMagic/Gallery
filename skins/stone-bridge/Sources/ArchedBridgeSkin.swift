import DockMagicKit
import SwiftUI

func pigment(_ rgb:Int) -> Color {
    Color(red:Double(rgb >> 16)/255, green:Double((rgb >> 8)&255)/255, blue:Double(rgb&255)/255)
}

struct ArchedBridgeSkin: DockSkin {
    let id = "arched-bridge"
    let name = "Arched Bridge"
    var shell: SkinShell { SkinShell(cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:pigment(0xa26922).opacity(0.1),
                   text:pigment(0x23241c), secondaryText:pigment(0x423f32), separator:pigment(0x847962))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g,_ in Bridge(c:c).stone(&g) }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,_ in Bridge(c:c).current(&g,t) }
            }
        }
    }
}

struct Span {
    let tile:CGRect
    let floor:CGFloat
    let rise:CGFloat
    let radius:CGFloat
    init(_ r:CGRect, space:CGFloat, side:Bool) {
        tile=r
        floor=r.maxY+min(side ? 4 : 8, max(0,space-0.5))
        rise=min(11,floor-r.maxY+min(5.5,r.height*0.09))
        radius=r.width*0.46
    }
    var crown:CGFloat { tile.minY + min(sideInset,tile.height*0.16) }
    var sideInset:CGFloat { min(10,tile.width*0.115) }
    var spring:CGFloat { min(floor-rise-1,crown+min(tile.height*0.62,tile.width*0.44)) }
    var width:CGFloat { min(tile.width*0.115,10,tile.height*0.15) }
    func point(_ u:CGFloat,_ thickness:CGFloat=0) -> CGPoint {
        let angle=u*CGFloat.pi/2
        let rx=tile.width/2-width*0.64+thickness
        return CGPoint(x:tile.midX+rx*sin(angle),
                       y:spring-(spring-crown+thickness)*cos(angle))
    }
    func curve(_ a:CGFloat,_ b:CGFloat,_ h:CGFloat, steps:Int=8) -> [CGPoint] {
        (0...steps).map { point(a+(b-a)*CGFloat($0)/CGFloat(steps),h) }
    }
    static func drift(_ t:Double, count:Int) -> (index:Int,u:Double)? {
        guard count>0 else {return nil}
        let phase=t.truncatingRemainder(dividingBy:24)
        guard phase<10 else {return nil}
        return (Int(t/24)%count,phase/10)
    }
}

func shape(_ pts:[CGPoint]) -> Path {
    Path { p in p.addLines(pts); p.closeSubpath() }
}
func wash(_ colors:[Int],_ y:CGFloat,_ end:CGFloat) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors.map(pigment)),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:end))
}
func line(_ g:inout GraphicsContext,_ pts:[CGPoint],_ ink:Int,_ width:CGFloat,_ opacity:Double=1) {
    var p=Path()
    p.addLines(pts)
    g.stroke(p,with:.color(pigment(ink).opacity(opacity)),style:StrokeStyle(lineWidth:width,lineCap:.round))
}

struct Bridge {
    let c:SkinContext
    var side:Bool { c.edge != .bottom }
    func span(_ i:Int) -> Span {
        let r=c.tiles[i]
        var limit=c.size.height
        if side {
            if i+1<c.tiles.count {limit=c.tiles[i+1].minY}
            else {
                for case let f? in [c.separator,c.addButton,c.settingsButton,c.pinButton] where f.minY>=r.maxY {
                    limit=min(limit,f.minY)
                }
            }
        }
        return Span(r,space:limit-r.maxY,side:side)
    }

    func stone(_ g:inout GraphicsContext) {
        let bounds=CGRect(origin:.zero,size:c.size)
        g.fill(Path(bounds),with:.color(pigment(0x938570)))
        // Staggered courses cross tile boundaries.
        let course:CGFloat=11
        for row in 0...Int(bounds.height/course) {
            for col in -1...Int(bounds.width/29) {
                let x=CGFloat(col)*29+(row%2==0 ? 0 : 14)
                let y=CGFloat(row)*course
                let block=CGRect(x:x+0.5,y:y+0.5,width:28,height:10)
                let tones=[0xbfae92,0xd4c2a3,0xc9b698,0xc3b399]
                g.fill(Path(roundedRect:block,cornerRadius:1.4),with:wash([0xf6e8cc,tones[(row*3+col+1)%4]],y,y+7))
            }
        }
        if side {
            let bank:CGFloat=c.edge == .left ? 0 : bounds.width-3
            g.fill(Path(CGRect(x:bank,y:0,width:3,height:bounds.height)),with:.color(pigment(0x498783)))
        }
        var previous:CGFloat=0
        for (i,r) in c.tiles.enumerated() {
            let s=span(i)
            let hot=c.hoveredIndex==i || c.pressedIndex==i
            arch(&g,s,hot)
            if !side {
                let left=r.minX+s.width*0.64
                pier(&g,previous,left,s)
                previous=r.maxX-s.width*0.64
            } else {
                pier(&g,3,r.minX+s.width*0.64,s)
                pier(&g,r.maxX-s.width*0.64,bounds.width-3,s)
                stream(&g,0,bounds.width,s.floor,s.rise)
            }
        }
        if !side, let last=c.tiles.indices.last {
            let s=span(last)
            pier(&g,previous,c.tiles[last].maxX+4,s)
            stream(&g,0,bounds.width,bounds.height,min(8,bounds.height-(c.settingsButton?.maxY ?? s.tile.maxY)-0.3))
        }
        if let end=c.settingsButton, side || c.tiles.isEmpty {
            let available=bounds.height-end.maxY
            stream(&g,side ? 0 : (c.tiles.last?.maxX ?? 0),bounds.width,bounds.height,max(0,available-0.3))
        }
        for case let f? in [c.pinButton,c.separator] {
            g.fill(Path(f.insetBy(dx:-1,dy:-1)),with:.color(pigment(0xe8d9bd)))
        }
        for (r,control) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
            guard let r else {continue}
            let p=Path(roundedRect:r,cornerRadius:3)
            let hot=c.hoveredControl==control || c.pressedControl==control
            g.fill(p,with:wash(hot ? [0xffedbd,0xf7b668] : [0xfff8e6,0xe2d3b9],r.minY,r.maxY))
            g.stroke(p,with:.color(pigment(0xb5a58c)),lineWidth:1)
        }
        if side {
            for case let button? in [c.pinButton,c.addButton] {
                let w=min(13,button.minX-3,button.height/1.8)
                if w>=6 { ivy(&g,button.minX/2,button.minY,w,2) }
            }
            if let r=c.settingsButton {
                let gap=bounds.width-r.maxX
                if gap>=9 {ivy(&g,r.maxX+gap/2,r.minY,min(gap-1,12,r.height/1.8),2)}
            }
        } else {
            for (i,r) in c.tiles.enumerated() where i%2==0 {
                let start=i==0 ? 0 : c.tiles[i-1].maxX
                let gap=r.minX-start
                if gap>=7 {ivy(&g,start+gap/2,2,min(gap,15,r.height/3.4),4)}
            }
            if let r=c.addButton {
                let gap=bounds.width-r.maxX
                if gap>=8 {ivy(&g,r.maxX+gap/2,3,min(15,gap-1,bounds.height/4),4)}
            }
        }
    }

    func stream(_ g:inout GraphicsContext,_ start:CGFloat,_ end:CGFloat,_ bottom:CGFloat,_ depth:CGFloat) {
        guard depth>0 else {return}
        let r=CGRect(x:start,y:bottom-depth,width:end-start,height:depth)
        g.fill(Path(r),with:wash([0x336966,0x589c95,0x98ccc0],r.minY,bottom))
        for i in 0..<Int(r.width/17) {
            let x=start+CGFloat(i)*17
            let y=r.midY+CGFloat(i%3-1)*depth*0.22
            line(&g,[CGPoint(x:x+2,y:y),CGPoint(x:x+CGFloat(8+i%7),y:y)],0xbde6ce,0.9,0.7)
        }
    }

    func pier(_ g:inout GraphicsContext,_ l:CGFloat,_ r:CGFloat,_ s:Span) {
        let w=r-l
        guard w>1 else {return}
        let y=s.spring
        let base=s.floor-s.rise*0.53
        let n=max(1,Int((base-y)/9))
        let h=(base-y)/CGFloat(n)
        for j in 0..<n {
            let a=y+CGFloat(j)*h
            let p=Path(roundedRect:CGRect(x:l,y:a,width:w,height:h),cornerRadius:1)
            g.fill(p,with:wash([0xf1ddba,j%2==0 ? 0xb59d79 : 0xcab493,0x988264],a,a+h))
            g.stroke(p,with:.color(pigment(0x73654f)),lineWidth:0.85)
        }
        if w>9 {
            let moss=shape([CGPoint(x:l,y:y+1),CGPoint(x:l+w*0.6,y:y+2),
                            CGPoint(x:l+w*0.53,y:y+6),CGPoint(x:l+w*0.32,y:y+5),
                            CGPoint(x:l+w*0.2,y:y+8),CGPoint(x:l,y:y+6)])
            g.fill(moss,with:wash([0x40502b,0x829348],y+1,y+7))
        }
        let cap=CGRect(x:l-1,y:y-2,width:w+2,height:4)
        g.fill(Path(roundedRect:cap,cornerRadius:1),with:wash([0xffebc9,0x867254],y-2,y+2))
    }

    func arch(_ g:inout GraphicsContext,_ s:Span,_ hot:Bool) {
        let r=s.tile
        let h=s.width
        let rim=s.curve(-1,1,0,steps:44)
        let base=s.floor
        let opening=shape(rim+[CGPoint(x:rim.last!.x,y:base),CGPoint(x:rim.first!.x,y:base)])
        g.fill(opening,with:wash(hot ? [0xffcb68,0xffedbf,0xffd384] : [0xe0cfae,0xfff8e7,0xeee1c7],s.crown,base))
        if hot {
            g.stroke(opening,with:.color(pigment(0xc17422)),lineWidth:2.5)
        }
        let n=max(3,Int(r.width/32))
        let key=min(0.21,max(0.05,15/r.width))
        let stone=[0xb59e80,0xc4b193,0xdbc9ac,0xbca486,0xd3be98]
        for j in -n...n {
            let a=key+CGFloat(abs(j)-1)*(1-key)/CGFloat(n)
            let b=a+(1-key)/CGFloat(n)
            let l:CGFloat=j==0 ? -key : (j<0 ? -b : a)
            let u:CGFloat=j==0 ? key : (j<0 ? -a : b)
            let top=h*(j==0 ? 1.18 : 1)
            let bottom:CGFloat=j==0 ? -h*0.26 : 0
            let outer=s.curve(l,u,top)
            let innerL:CGFloat = abs(abs(l)-key)<0.0001 ? l*0.76 : l
            let innerU:CGFloat = abs(u-key)<0.0001 || abs(u+key)<0.0001 ? u*0.76 : u
            let inner=s.curve(innerU,innerL,bottom)
            let p=shape(outer+inner)
            let warm=hot && j==0
            let shade=stone[(j+n)%stone.count]
            let y=s.point((u+l)/2,h).y
            g.fill(p,with:wash(warm ? [0xffe277,0xffaa2a,0xce5312] : [0xf6e7c9,shade,0xaa9272],y,y+h*1.2))
            g.stroke(p,with:.color(pigment(warm ? 0xa54b16 : 0x786750)),lineWidth:1.15)
            line(&g,s.curve(l+0.007,u-0.007,top-1.4),0xfff2d4,1,0.85)
            if abs(j)==n || j == -n+1 {
                line(&g,s.curve(l,u,h*0.68),0x536132,h*0.65)
                line(&g,s.curve(l,(l+u)/2,h*0.76),0x94a440,h*0.40)
            }
        }
        // Feather the masonry into a quiet field behind edge-aligned labels.
        let quiet=r.insetBy(dx:5,dy:10)
        if quiet.height>0 {
            let ink=pigment(hot ? 0xffe4a3 : 0xf9efdb)
            for k in 0..<5 {
                let inset=CGFloat(k)
                let p=Path(roundedRect:quiet.insetBy(dx:inset-3,dy:inset-1),cornerRadius:5)
                g.fill(p,with:.color(ink.opacity(0.31)))
            }
        }
        if !side { stream(&g,r.minX,r.maxX,base,s.rise) }
    }

    func ivy(_ g:inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ count:Int) {
        var a=g
        a.translateBy(x:x,y:y)
        a.scaleBy(x:w,y:w)
        line(&a,[.zero,CGPoint(x:0.08,y:0.7),CGPoint(x:-0.08,y:CGFloat(count-1)*0.78)],0x526035,0.14)
        for i in 0..<count {
            var b=a
            b.translateBy(x:0,y:CGFloat(i)*0.78)
            b.scaleBy(x:i%2==0 ? 1 : -1,y:1)
            let p=Path { p in
                p.move(to:.zero)
                p.addQuadCurve(to:CGPoint(x:0.46,y:0.53),control:CGPoint(x:0.48,y:-0.12))
                p.addLine(to:CGPoint(x:0.28,y:0.5))
                p.addLine(to:CGPoint(x:0.43,y:0.99))
                p.addQuadCurve(to:CGPoint(x:-0.34,y:0.32),control:CGPoint(x:-0.3,y:0.85))
                p.addLine(to:CGPoint(x:-0.18,y:0.36))
                p.addQuadCurve(to:.zero,control:CGPoint(x:-0.25,y:-0.02))
            }
            b.fill(p,with:.color(pigment(i==1 ? 0x748239 : 0x405b30)))
            line(&b,[CGPoint(x:0,y:0.1),CGPoint(x:0.29,y:0.91)],0xc4c67e,0.075)
        }
    }

    func current(_ g:inout GraphicsContext,_ t:Double) {
        let drift=Span.drift(t,count:c.tiles.count)
        for i in c.tiles.indices {
            let s=span(i)
            let x=s.tile.midX
            let y=s.floor-s.rise*0.47
            for j in 0..<max(2,Int(s.radius/10)) {
                let phase=t*0.8+Double(i+j*3)
                let u=Double((j*37+i*11)%91)/91-0.5
                let cx=x+s.radius*(u*1.35+0.07*sin(phase))
                let cy=y+s.rise*(Double(j%3)-1)*0.15
                line(&g,[CGPoint(x:cx-3,y:cy),CGPoint(x:cx+3+2*cos(phase),y:cy)],0xd9ffed,1,0.55+0.25*sin(phase))
            }
            if c.hoveredIndex==i || c.pressedIndex==i {
                for k in 0...1 {
                    let u=(t/2.8+Double(k)*0.5).truncatingRemainder(dividingBy:1)
                    let w=min(78,s.radius*1.52)*(0.19+0.81*u)
                    let h=s.rise*(0.22+0.42*u)
                    let p=Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
                    g.stroke(p,with:.color(pigment(0xffffdb).opacity(1-pow(u,5))),lineWidth:1.15)
                }
            }
            if let d=drift,d.index==i {
                let length=min(24,s.rise*2.05,s.radius*0.79)
                guard length>=7 else {continue}
                var a=g
                a.opacity=min(1,min(d.u,1-d.u)*10)
                a.translateBy(x:x+(d.u-0.5)*s.radius*1.18,y:s.floor-s.rise*0.49)
                a.rotate(by:.degrees(6*sin(t*1.2)))
                a.scaleBy(x:length,y:length)
                let p=Path { p in
                    p.move(to:CGPoint(x:-0.5,y:0.06))
                    p.addQuadCurve(to:CGPoint(x:0.48,y:-0.07),control:CGPoint(x:-0.15,y:-0.4))
                    p.addQuadCurve(to:CGPoint(x:-0.5,y:0.06),control:CGPoint(x:0.12,y:0.43))
                }
                a.fill(p,with:wash([0xffdf65,0xf18a14],-0.18,0.18))
                a.stroke(p,with:.color(pigment(0x863e12)),lineWidth:0.045)
                line(&a,[CGPoint(x:-0.6,y:0.08),CGPoint(x:0.31,y:-0.04)],0x93451b,0.075)
            }
        }
    }
}
