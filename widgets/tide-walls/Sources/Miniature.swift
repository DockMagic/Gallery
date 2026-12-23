import SwiftUI

let deepSea = Color(red:0.015,green:0.31,blue:0.55)
let shade = Color(red:0.68,green:0.32,blue:0.09)
let honey = Color(red:0.97,green:0.66,blue:0.24)
let sunlit = Color(red:1,green:0.88,blue:0.50)

func polygon(_ points: [(Double,Double)]) -> Path {
    var p = Path()
    p.addLines(points.map { CGPoint(x:$0.0,y:$0.1) })
    p.closeSubpath()
    return p
}

extension GraphicsContext {
    mutating func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double,_ color:Color) {
        fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
    }
    mutating func disk(_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
        box(x-r,y-r,r*2,r*2,r,color)
    }
    mutating func pennant(_ x:Double,_ y:Double,_ scale:Double,_ bend:Double = 0) {
        var flag = self
        flag.translateBy(x:x,y:y)
        flag.scaleBy(x:scale,y:scale)
        flag.box(-2,0,4,39,2,navy)
        var p = Path()
        p.move(to:.init(x:1,y:1))
        p.addCurve(to:.init(x:39,y:4+bend),control1:.init(x:15,y:-7),control2:.init(x:22,y:12+bend))
        p.addLine(to:.init(x:31,y:13+bend))
        p.addLine(to:.init(x:38,y:21+bend))
        p.addCurve(to:.init(x:1,y:19),control1:.init(x:21,y:29+bend),control2:.init(x:16,y:11))
        p.closeSubpath()
        flag.fill(p,with:.color(coral))
        flag.disk(12,10,4,.white)
        flag.disk(0,-1,3,honey)
    }
}

struct Miniature: View {
    let game: Beach
    let main: String
    let full: Bool
    let ready: Bool
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let pitch = w/5
            let small = w < 48
            let horizon = h * (full ? 0.53 : 0.49)
            g.box(0,0,w,h,0,sky)
            g.box(0,horizon,w,h,0,sand)
            let unit = min(horizon/44,w/190)
            if full { g.disk(w*0.09,horizon*0.41,unit*14,.yellow) }
            let pole = w*(small ? 0.055 : full ? 0.13 : 0.075)
            let scale = unit * (small ? 0.69 : full ? 0.91 : 0.90)
            g.pennant(pole,horizon-scale*38,scale)
            if full {
                g.box(pole-unit*18,horizon-unit*10,unit*36,unit*14,unit*2,shade)
                for n in -1...1 { g.box(pole+unit*Double(n)*13-5*unit,horizon-16*unit,10*unit,16*unit,unit,honey) }
            }
            let size = full ? min(h*0.26,w*0.176) : min(h*0.40,w*0.205)
            let font = Font.system(size:max(10,size),weight:.heavy,design:.rounded).width(w < 90 ? .condensed : .standard)
            let tx = w * (small ? 0.60 : full ? 0.655 : 0.62)
            var title = g
            title.translateBy(x:tx,y:horizon*(full && ready ? 0.33 : 0.52))
            title.scaleBy(x:small ? 0.72 : full ? 1 : 0.89,y:1)
            title.draw(Text(main).font(font).foregroundColor(navy),at:.zero)
            if full && ready {
                g.draw(Text(game.record).font(roundFont(max(10,h*0.15))).foregroundColor(navy),at:CGPoint(x:tx,y:horizon*0.77))
            }
            let sea = h*0.86
            for i in 0..<5 {
                let x = pitch*(Double(i)+0.5)
                let top = horizon+h*0.06
                g.box(x-pitch*0.38,top,pitch*0.76,sea-top,unit*3,shade)
                g.box(x-pitch*0.38,top,pitch*0.70,sea-top-unit,unit*2,honey)
                g.box(x-pitch*0.38,top,pitch*0.70,h*0.08,unit*2,sunlit)
                if full { g.box(x-pitch*0.38,top+h*0.14,pitch*0.76,unit,0,shade) }
            }
            g.box(0,sea-1,w,h,0,.white)
            g.box(0,sea,w,h,0,ocean)
            if let wave = game.next {
                let x = pitch*(Double(wave.lane)+0.5)
                let y = sea-h*(0.085+0.046*Double(min(5,max(3,wave.power))))
                let r = pitch*0.48
                for offset in [0.05,0.0] {
                    let v = y-offset*h
                    var p = Path()
                    p.move(to:.init(x:x-r,y:h))
                    p.addQuadCurve(to:.init(x:x+r,y:v+unit*2),control:.init(x:x-r,y:v-h*0.15))
                    p.addQuadCurve(to:.init(x:x+r,y:h),control:.init(x:x+r*0.88,y:v+h*0.08))
                    g.fill(p,with:.color(offset > 0 ? .white : deepSea))
                }
                if pitch >= 9.5 && h >= 30 {
                    g.draw(Text(String(wave.power)).font(roundFont(max(10,min(h*0.27,pitch*0.72)))).foregroundColor(.white),at:.init(x:x,y:h*0.78))
                }
            }
        }
    }
}

extension GraphicsContext {
    // A block is 13 points tall, with a receding top and a shaded right face.
    mutating func brick(_ level:Int) {
        let outline = polygon([(-24,-4),(-13,-12),(24,-12),(24,1),(13,9),(-24,9)])
        stroke(outline,with:.color(shade),style:StrokeStyle(lineWidth:2,lineJoin:.round))
        fill(outline,with:.color(shade))
        fill(polygon([(-24,-4),(13,-4),(13,8),(-24,8)]),with:.color(honey))
        fill(polygon([(13,-4),(24,-12),(24,0),(13,8)]),with:.color(Color(red:0.82,green:0.43,blue:0.11)))
        fill(polygon([(-24,-4),(-13,-12),(24,-12),(13,-4)]),with:.color(sunlit))
        box(-24,-4,37,1.4,0,.white.opacity(0.66))
        box(-24,-3,1.6,10,0,sunlit)
        for k in 0..<10 {
            let x = Double((k*13+level*7)%32)-20
            disk(x,Double((k*5+level*3)%8)-1,k%2 == 0 ? 0.95 : 0.65,k%3 == 0 ? sunlit : shade.opacity(0.48))
        }
        for k in 0..<5 { disk(Double(k*7-14),Double(k%3)-9,0.85,honey) }
    }

    mutating func tower(_ x:Double,_ base:Double,_ height:Double,_ angle:Double = 0) {
        var b = self
        b.translateBy(x:x,y:base)
        b.rotate(by:.degrees(angle))
        b.box(-21,-height,42,height,3,shade)
        b.box(-21,-height,35,height-2,2,honey)
        b.box(-20,-height,5,height-3,2,sunlit)
        for j in 0..<3 {
            let dx = Double(j*16-22)
            b.box(dx,-height-10,13,15,2,shade)
            b.box(dx,-height-10,10,13,2,honey)
            b.box(dx,-height-10,12,4,1,sunlit)
        }
        b.box(-7,12-height,9,17,4,shade)
        b.box(-6,13-height,6,13,3,navy)
        for j in 0..<4 {
            b.box(Double(j%2*15-15),-5-Double(j*4),9,3,1,shade.opacity(0.42))
        }
    }

    mutating func shell(_ x:Double,_ y:Double,_ angle:Double,_ color:Color) {
        var b = self
        b.translateBy(x:x,y:y)
        b.rotate(by:.degrees(angle))
        b.box(-9,5,18,7,3,shade.opacity(0.4))
        for i in -2...2 {
            var petal = b
            petal.rotate(by:.degrees(Double(i)*24))
            petal.box(-5,-19,10,24,5,color)
            petal.box(-3,-17,3,14,1.5,.white.opacity(0.62))
        }
        b.box(-6,1,12,6,3,color)
    }

    mutating func celebration(_ win:Bool,_ score:Int,_ bend:Double) {
        box(0,0,440,154,0,sky)
        disk(354,67,53,.white.opacity(0.24))
        disk(354,67,41,.yellow)
        for x in [62.0,122,288,389] {
            let y = x == 62 ? 47.0 : 95
            disk(x,y,16,.white)
            disk(x+19,y+3,12,.white)
            box(x-32,y,73,14,7,.white)
        }
        box(-10,132,460,50,23,sand)
        box(90,153,260,25,12,shade.opacity(0.25))
        pennant(220,14,1.6,bend)
        box(148,99,144,68,6,shade)
        box(148,99,144,63,4,honey)
        tower(220,128,56)
        tower(143,168,67)
        tower(297,168,67)
        for j in 0..<6 { box(166+Double(j)*19,111,13,16,2,sunlit) }
        box(165,123,110,43,3,honey)
        box(197,123,46,60,22,sunlit)
        box(202,128,36,52,18,shade)
        box(207,132,27,48,14,navy)
        box(122,166,196,20,9,sand)
        shell(55,187,-22,coral)
        shell(380,211,30,Color.pink)
        shell(87,253,36,Color.orange)
        shell(335,257,-16,coral)
        box(113,184,214,77,19,shade)
        box(113,179,214,77,19,honey)
        box(118,183,204,68,15,Color(red:1,green:0.97,blue:0.83))
        for x in [132.0,308] { disk(x,217,4,shade) }
        draw(Text(win ? "FINAL SCORE" : "DEFEND THE FLAG").font(roundFont(13)).foregroundColor(ocean),at:.init(x:220,y:200))
        draw(Text(win ? String(score) : "10 waves").font(roundFont(win ? 36 : 29)).foregroundColor(navy),at:.init(x:220,y:229))
        if win {
            for i in 0..<20 {
                let x = Double(i*71%410+15)
                if abs(x-220) < 52 { continue }
                var paper = self
                paper.translateBy(x:x,y:Double(i*37%95+8))
                paper.rotate(by:.degrees(Double(i*51)))
                paper.box(-3,-5,6,11,2,[coral,ocean,.white,honey][i%4])
            }
        }
    }
}
