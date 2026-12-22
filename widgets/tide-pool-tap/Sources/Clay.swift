import SwiftUI

func poolColor(_ n:Int) -> Color {
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}

struct Clay {
    var g:GraphicsContext
    func blob(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ light:Int,_ dark:Int,_ angle:Double = 0) {
        var a=g
        a.translateBy(x:x,y:y)
        a.rotate(by:.radians(angle))
        a.scaleBy(x:w,y:h)
        let p=Path(ellipseIn:CGRect(x:-0.5,y:-0.5,width:1,height:1))
        a.fill(p,with:.radialGradient(Gradient(stops:[
            .init(color:poolColor(light),location:0),
            .init(color:poolColor(light),location:0.22),
            .init(color:poolColor(dark),location:0.79)
        ]),center:CGPoint(x:-0.13,y:-0.23),startRadius:0,endRadius:0.84))
    }
    func shine(_ x:Double,_ y:Double,_ w:Double) {
        var a=self
        a.g.opacity *= 0.5
        a.blob(x,y,w,w*0.43,0xffffff,0xffefd0,-0.35)
    }
    func crab(){
        for s:Double in [-1,1] {
            blob(s*29,-5,10,22,0xff8543,0xab2820,s*0.72)
            blob(s*36,-17,23,22,0xff884c,0xba2420)
            blob(s*42,-24,11,17,0xff9854,0xe74329,-s*0.14)
            blob(s*31,-22,9,13,0xff9e52,0xe94b28,-s*0.42)
            shine(s*36-3,-19,6)
        }
        blob(0,-7,59,37,0xff8241,0xce3020)
        for s:Double in [-1,1] {
            blob(s*12,-24,21,23,0xff8445,0xdf4025)
            blob(s*12,-25,17,18,0xfffdeb,0xffdda9)
            blob(s*11,-24,10,12,0x563028,0x281623)
            blob(s*11-1.6,-26,3.4,3.4,0xffffff,0xffffff)
            blob(s*17,-11,9,5,0xffac83,0xff796b)
        }
        var p=Path()
        p.move(to:.init(x:-5,y:-11))
        p.addQuadCurve(to:.init(x:5,y:-11),control:.init(x:0,y:-4))
        g.stroke(p,with:.color(poolColor(0x662622)),style:StrokeStyle(lineWidth:2.6,lineCap:.round))
    }
    func urchin(){
        for i in 0..<15 {
            let a=Double(i)*2*Double.pi/15
            blob(25*cos(a),-10+25*sin(a),21,9,0x996cc5,0x422053,a)
        }
        blob(0,-10,54,49,0x9462ba,0x301d52)
        for s:Double in [-1,1] {
            blob(s*10,-14,13,15,0xfff9d7,0xffca89)
            blob(s*9,-14,8,10,0x342339,0x160e29)
            blob(s*11,-21,17,5,0x513265,0x311945,-s*0.38)
        }
    }
    func rock(_ i:Int) {
        let warm=i%3==0
        blob(-23,9,45,24,0xd5ae86,0x845944,-0.18)
        blob(4,5,68,35,warm ? 0xe2b58e:0xb8a497,warm ? 0x94634f:0x665458,0.09)
        blob(35,14,26,15,0xf4cf97,0xa37157,-0.19)
        shine(-8,-6,13)
        blob(14,2,6,4,0x927261,0xceb495)
        blob(20,6,4,3,0x886552,0xc49f85)
        blob(-32,7,7,5,0xffda93,0xd68a52)
    }
    func shadow(){
        g.fill(Path(ellipseIn:.init(x:-49,y:4,width:100,height:23)),with:.color(poolColor(0x074455).opacity(0.34)))
    }
    func pool(_ t:Double){
        let rect=CGRect(x:0,y:0,width:392,height:282)
        g.fill(Path(rect),with:.linearGradient(Gradient(colors:[poolColor(0x167d87),poolColor(0x4cc5bb),poolColor(0xa0e3c6)]),startPoint:.zero,endPoint:.init(x:90,y:300)))
        for i in 0..<54 {
            let x=Double((i*89)%388)+2
            let y=Double((i*i*43+13)%278)
            let r=Double(i%4)+1
            let p=Path(ellipseIn:.init(x:x,y:y,width:r*2,height:r*2))
            g.stroke(p,with:.color(.white.opacity(0.33)),lineWidth:1.2)
            shine(x+r*0.6,y+r*0.6,r)
        }
        for s:Double in [0,392] {
            for j in 0..<3 {
                let d:Double=s==0 ? 1 : -1
                let y=Double(j)*104+(s==0 ? 62 : 24)
                for k in 0..<4 {
                    let f=Double(k)
                    blob(s+d*(3+f*3),y+f*6,10,42-f*4,0x9cd978,0x14866a,d*(f*0.34-0.32))
                }
                blob(s,y+27,47,34,0xf0c488,0xb88463)
            }
        }
        for (x,y):(Double,Double) in [(23,103),(359,263)] {
            for i in 0..<5 {
                let a=Double(i)*1.25664+0.24
                blob(x+7*cos(a),y+7*sin(a),19,9,0xffb060,0xd35934,a)
            }
            blob(x,y,15,15,0xffb060,0xef773e)
            shine(x-2,y-3,5)
        }
    }
    func foam(_ phase:Double){
        let x=phase*650-85
        var p=Path()
        p.move(to:.init(x:x-190,y:0))
        for j in 0...48 {
            let y=Double(j)*6
            p.addLine(to:.init(x:x+18*sin(y/34+phase*4),y:y))
        }
        p.addLine(to:.init(x:x-190,y:288))
        g.fill(p,with:.linearGradient(Gradient(colors:[.clear,poolColor(0x148fa2),poolColor(0x77ede0),.white]),startPoint:.init(x:x-190,y:0),endPoint:.init(x:x+19,y:0)))
        for j in 0...32 {
            let y=Double(j)*9
            let u=x+18*sin(y/34+phase*4)
            let r=Double(j*7%11)+16
            blob(u,y,r,r,0xfffef0,0xc9fff4)
            blob(u+19+6*sin(y),y,6,6,0xffffff,0xcffffe)
            blob(u-24-13*cos(y),y,9,9,0xddfffa,0x74dedb)
        }
    }
}
