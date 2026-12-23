import SwiftUI

func dye(_ h:Int)->Color {
    Color(red:Double(h>>16)/255,green:Double((h>>8)&255)/255,blue:Double(h&255)/255)
}
let sea=dye(0x083e46), cream=dye(0xfff1cf), gold=dye(0xffbf50)
extension GraphicsContext {
    func disc(_ x:Double,_ y:Double,_ r:Double,_ color:Color,_ ry:Double?=nil) {
        let b=ry ?? r
        fill(Path(ellipseIn:CGRect(x:x-r,y:y-b,width:r*2,height:b*2)),with:.color(color))
    }
    func line(_ pts:[CGPoint],_ w:Double,_ col:Color) {
        var path=Path()
        path.addLines(pts)
        stroke(path,with:.color(col),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))
    }
    func floorTiles(_ size:CGSize,_ unit:Double) {
        fill(Path(CGRect(origin:.zero,size:size)),with:.color(dye(0xc28454)))
        let palette=[0xffdc9e,0xf7c888,0xffd495,0xfaca8a,0xffda9a]
        for i in 0...Int(size.width/unit) {
            for j in 0...Int(size.height/unit) {
                let x=Double(i)*unit,y=Double(j)*unit
                let box=CGRect(x:x+0.8,y:y+0.8,width:unit-1.6,height:unit-1.6)
                fill(Path(roundedRect:box,cornerRadius:unit*0.13),with:.color(dye(palette[(i*i+3*j+i*j)%5])))
                line([CGPoint(x:x+3,y:y+unit-4),CGPoint(x:x+3,y:y+3),CGPoint(x:x+unit-4,y:y+3)],1,cream.opacity(0.55))
                var g=self
                g.translateBy(x:x,y:y)
                g.rotate(by:.degrees(45))
                let r=unit*0.119
                g.fill(Path(CGRect(x:-r,y:-r,width:2*r,height:2*r)),with:.color(dye(0x226475)))
                g.disc(0,0,r*0.38,cream)
                if unit>36 {
                    for k in 0..<9 {
                        let a=Double((i*19+j*23+k*17)%47)+8
                        disc(x+a,y+Double((k*k*17+i*3+j*7)%47)+8,0.95,dye(0x9e542d).opacity(0.19),0.6)
                    }
                }
            }
        }
    }
    func pillar(_ p:CGPoint,_ a:Double,_ l:Double,_ scale:Double=1) {
        var g=self
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:scale,y:scale)
        g.rotate(by:.radians(a))
        g.fill(Path(roundedRect:CGRect(x:-24,y:-24,width:l+48,height:48),cornerRadius:24),with:.color(dye(0x302947).opacity(0.74)))
        g.disc(2,0,27,dye(0x6d4131))
        g.disc(0,0,26,cream)
        g.disc(0,0,23,dye(0xc78b51))
        for _ in 0..<16 {
            g.disc(19,0,4,dye(0xffe6b0))
            g.rotate(by:.degrees(22.5))
        }
        g.disc(0,0,18,dye(0xb97844))
        g.disc(-1,0,16,dye(0xfff5d8))
        g.disc(0,0,12,dye(0xf4ce92))
        g.disc(1,0,11,cream)
    }
    func fig(_ p:CGPoint) {
        var g=self
        g.translateBy(x:p.x,y:p.y)
        g.disc(-3,4,13,dye(0x62383b).opacity(0.52))
        g.line([.zero,CGPoint(x:2,y:-15)],4,sea)
        g.disc(8,-12,7,dye(0x387542),3.6)
        g.disc(0,1,12,dye(0x4a174c),13)
        g.disc(0,-4,8,dye(0x4a174c),9)
        g.disc(0,1,9,cream,10.5)
        g.disc(0,1,7.5,dye(0xd92858),9)
        for i in 0..<8 { g.disc(5*cos(Double(i)*0.78),1+6*sin(Double(i)*0.78),0.95,gold) }
        g.disc(0,1,1.5,cream)
    }
    func gecko(_ p:CGPoint,_ a:Double,_ s:Double,_ heat:Double) {
        var g=self
        g.translateBy(x:p.x,y:p.y)
        g.rotate(by:.radians(a))
        g.scaleBy(x:s,y:s)
        let ink=dye(0x113733)
        let skin=Color(red:min(0.98,0.15+1.36*heat),green:0.76-0.56*heat*heat,blue:0.12+0.16*(1-heat))
        for side in [-1.0,1.0] {
            var f=g
            f.scaleBy(x:1,y:side)
            for sign in [-1.0,1.0] {
                let toe=CGPoint(x:14*sign,y:13)
                let limb=[CGPoint(x:6*sign,y:3),CGPoint(x:5*sign,y:11),toe]
                f.line(limb,5,ink)
                f.line(limb,2.7,skin)
                for i in -1...1 {
                    let tip=CGPoint(x:toe.x+Double(i)*3,y:16-Double(abs(i)))
                    f.line([toe,tip],1.4,ink)
                    f.disc(tip.x,tip.y,1.35,ink)
                }
            }
        }
        for width in [2.0,0.0] {
            let col=width>0 ? ink:skin
            for i in 0...36 {
                let t=Double(i)/36
                g.disc(-7-27*t+7*pow(t,5),10*sin(t*4.1),4.9-4.4*t+width*0.72,col)
            }
            g.disc(0,0,13+width,col,6.9+width)
            g.disc(14,0,8.2+width,col,6.6+width)
        }
        for y in [-4.8,4.8] {
            g.disc(15,y,3.1,ink)
            g.disc(15,y,2,gold)
            g.disc(15.5,y,1.2,ink)
        }
        for i in -2...1 {
            g.disc(Double(i)*4,0,1.6,cream)
            for y in [-4.0,4.0] { g.disc(Double(i)*4+2,y,1,ink.opacity(0.6)) }
        }
    }
}
