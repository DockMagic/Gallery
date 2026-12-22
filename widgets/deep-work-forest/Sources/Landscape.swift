import SwiftUI
import DockMagicKit

struct Landscape: View, Equatable {
    let night: Bool

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x:size.width/432,y:size.height/240)
            var b = Brush(c:context)
            let paper = Path(CGRect(x:0,y:0,width:432,height:240))
            b.wash(paper, night ? [ink(0x152f42),ink(0x336060),ink(0x798368)] :
                     [ink(0xf9f7e9),ink(0xfffbef),ink(0xe3ebd2)],pt(224,12),pt(176,240))
            b.halo(71,102,144,ink(night ? 0x8bb8ab : 0xffdd95,0.48))
            for i in 0..<55 {
                let x = b.noise()*233, y = b.noise()*154+48, d = b.noise()*85+22
                b.dot(x,y,d,d*0.86,ink(i%3 == 0 ? 0xffdd96 : 0x69b9a8,0.055))
            }
            b.dot(47,90,46,46,ink(night ? 0xffedac : 0xffbf63,0.77))
            b.halo(47,90,38,ink(0xffedac,0.56))
            for layer in 0...4 {
                let color = [0x92b7a6,0x689c8d,0x59927a,0x9ca64e,0x598353][layer]
                for pass in 0..<3 {
                    var hills = Path()
                    hills.move(to:pt(0,240))
                    var h = 0.0
                    for i in 0...216 {
                        h = h*0.91 + b.noise()*3 - 1.5
                        let x = Double(2*i)
                        let y = 100 + Double(layer)*25 + sin(x/40+Double(layer))*14 + min(x,432-x)*0.52
                        hills.addLine(to:pt(x,y+h+Double(pass)*1.4))
                    }
                    hills.addLine(to:pt(432,240))
                    b.wash(hills,[ink(color,0.19),ink(color,0.03)],pt(0,112),pt(217,206))
                }
            }
            for i in 0..<1950 {
                let x = b.noise()*432, y = b.noise()*240, r = b.noise()*2+0.3
                b.dot(x,y,r,r,ink(i%2 == 0 ? 0xffffff : 0x506943,0.055))
            }
            for side in [1.0,-1.0] {
                var edge = b
                if side < 0 {
                    edge.c.translateBy(x:432,y:60)
                    edge.c.scaleBy(x:-0.56,y:0.79)
                }
                for j in 0...4 {
                    let x = 12.0+Double(j)*11
                    let y = 133+Double(j)*20
                    edge.arc(x,244,x-27,y+23,x,y,ink(0x476440,0.51),1.2)
                    for i in 0..<9 {
                        let t = Double(i)/10
                        let u = x-54*t*(1-t), v = y+(244-y)*(0.44*t+0.56*t*t)
                        let d = i%2 == 0 ? 1.0 : -1.0
                        edge.blade(u,v,d*(9+b.noise()*18),-11-b.noise()*21,8+b.noise()*6,
                                   j%2 == 0 ? 0x376b5d : 0x788e41, j%2 == 0 ? 0x8aba87 : 0xc2ca65)
                    }
                }
                for i in 0...45 {
                    let x = b.noise()*81, y = 199+b.noise()*53, d = b.noise()*4
                    edge.dot(x,y,d,d,ink(i%3 == 0 ? 0xf3a051 : 0xfffbcd,0.86))
                }
            }
            for _ in 0..<38 {
                let x = b.noise()*198, y = b.noise()*155+42, d = b.noise()*2.6+0.75
                b.dot(x,y,d,d,ink(night ? 0xffeb96 : 0xb67b22,0.49))
            }
        }.clipped().accessibilityHidden(true)
    }
}

struct Lights: View {
    var time: Double
    let night: Bool
    var body: some View {
        Canvas { c,size in
            let b = Brush(c:c)
            let s = min(size.width,size.height)
            for i in 0..<(night ? 13 : 5) {
                let n = Double(i)*2.41
                let wave = cos(time*1.2+n)
                let x = size.width*(0.5 + 0.39*cos(n+0.28*sin(time*0.55+n)))
                let y = size.height*(0.52 + 0.37*sin(3*n+0.25*cos(time*0.48+n)))
                let r = s*(night ? 0.065 : 0.031)
                b.halo(x,y,r,ink(0xffdb44,0.61+0.34*wave))
                b.dot(x,y,r*0.34,r*0.34,ink(0xfffea7,0.8+0.2*wave))
                b.dot(x,y,r*0.18,r*0.18,.white)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct Plank: View {
    var body: some View {
        Canvas { c,size in
            let w = size.width
            var b = Brush(c:c)
            let board = Path(roundedRect:CGRect(x:0,y:0,width:w,height:10),cornerRadius:3)
            b.wash(board,[ink(0xf3d79e),ink(0xe1b879),ink(0xbe8859),ink(0xe3b87f)],pt(0,0),pt(0,10))
            b.c.clip(to:board)
            for i in 0..<64 {
                let x = b.noise()*w, y = b.noise()*10
                b.arc(x,y,x+32,y+b.noise()*4-2,x+b.noise()*92,y,ink(i%2 == 0 ? 0x81441d : 0xffffdf,0.24),0.65)
            }
        }.frame(height:10).shadow(color:ink(0x704526,0.18),radius:4,y:4)
    }
}
