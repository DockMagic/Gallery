import SwiftUI

let navy = Color(red:0.045,green:0.23,blue:0.32)
let sky = Color(red:0.52,green:0.88,blue:1)
let sand = Color(red:1,green:0.88,blue:0.63)
let ocean = Color(red:0,green:0.46,blue:0.57)
let coral = Color(red:0.94,green:0.25,blue:0.18)
func roundFont(_ size: CGFloat) -> Font { .system(size:size,weight:.bold,design:.rounded) }

struct BeachArt: View, Animatable {
    let before, after: Beach
    var t: Double
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }
    var body: some View {
        Canvas { context, _ in paint(&context) }.frame(width:440,height:330).clipped()
    }
    func paint(_ g: inout GraphicsContext) {
        let gold = Color(red:1,green:0.71,blue:0.29)
        let crust = Color(red:0.74,green:0.36,blue:0.12)
        let light = Color(red:1,green:0.94,blue:0.76)
        func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double,_ color:Color) {
            g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
        }
        func dot(_ x:Double,_ y:Double,_ r:Double,_ c:Color) { rect(x-r,y-r,r*2,r*2,r,c) }
        rect(0,0,440,330,0,sky)
        dot(370,36,31,.white.opacity(0.26))
        dot(370,36,24,.yellow)
        for x in [52.0,113,296] {
            let y = x == 113 ? 22.0 : 45
            dot(x,y,12,.white)
            rect(x-23,y-2,50,11,6,.white)
        }
        rect(-20,65,480,300,30,sand)
        for i in 0..<120 {
            dot(Double(i*97%440),Double(74+i*43%198),Double(i%3+1)/2,crust.opacity(0.19))
        }
        // Keep the flag standing until the crest arrives.
        if !after.lost || (before.playing && t < 0.47) {
            g.pennant(220,7,0.87)
            for x in [173.0,205,237] {
                let y = x == 205 ? 36.0 : 48
                rect(x,y,30,74-y,3,crust)
                rect(x,y,28,72-y,3,gold)
                for k in 0..<3 { rect(x+Double(k)*11,y-5,8,9,2,gold) }
                rect(x+10,y+6,8,12,4,crust)
            }
            rect(211,52,18,22,8,crust)
        } else {
            g.tower(188,78,48,-55)
            g.tower(255,80,39,68)
            for j in 0..<5 {
                var rubble = g
                rubble.translateBy(x:155+Double(j)*32,y:76-Double(j%2)*10)
                rubble.rotate(by:.degrees(Double(j*37-46)))
                rubble.brick(j)
            }
            var drowned = g
            drowned.translateBy(x:211,y:110)
            drowned.rotate(by:.degrees(-52))
            drowned.pennant(0,0,1.85)
        }
        let ruined = after.lost && (!before.playing || t >= 0.47)
        let showcase = !before.playing && !before.lost
        let phase = showcase ? 0 : t
        if showcase {
            g.celebration(before.round == 10,before.blocks,5*sin(t*4*Double.pi)*(1-t))
        }
        let lane = before.next?.lane ?? -1
        let center = 44 + 88*Double(lane)
        var reach = 0.0
        var power = before.next?.power ?? 0
        for row in 0..<3 where power > 0 {
            reach = 54+64*Double(row)
            power -= before.cells[row*5+lane]
        }
        if after.lost { reach = 218 }
        var debris = [GraphicsContext]()
        if lane >= 0 { rect(center-40,80,80,196,16,.white.opacity(0.45)) }
        for i in 0..<15 where !showcase {
            let x = 44+Double(i%5)*88
            let y = 268-Double(i/5)*64
            g.fill(polygon([(x-32,y-1),(x-14,y-20),(x+34,y-20),(x+18,y+2)]),with:.color(crust.opacity(0.25)))
            if before.cells[i] == 0 && before.playing {
                rect(x-7,y-11,14,3,1.5,crust)
                rect(x-1.5,y-17,3,15,1.5,crust)
            }
            for level in 0..<before.cells[i] {
                let removed = level >= after.cells[i]
                let delay = (28+Double(i/5)*64)/max(1,reach)*0.48
                let fall = removed ? min(1,max(0,(t-delay)*4)) : 0
                if fall >= 1 { continue }
                var b = g
                let dir = i%5 < lane || (i%5 == lane && level%2 == 0) ? -1.0 : 1.0
                b.translateBy(x:x+dir*fall*57,y:y-Double(level)*13-9-40*sin(fall*Double.pi))
                b.rotate(by:.degrees(dir*fall*126))
                if removed && fall > 0 {
                    b.opacity = min(1,(1-fall)*2.2)
                    debris.append(b)
                } else { b.brick(level) }
            }
        }
        let advance = min(phase/0.48,(1-phase)/0.52)
        let flood = ruined ? (before.playing ? min(1,(t-0.47)*6) : 1) : 0
        var water = Path()
        water.move(to:CGPoint(x:-10,y:340))
        for n in -2...90 {
            let x = Double(n)*5
            let d = abs(x-center)
            let spread = max(0,1-pow(d/60,4))
            let spill = max(0,1-pow(d/135,6))*max(0,reach-48)
            let rise = max(advance*max(spread*reach,spill),flood*209)
            let y = 285+4*sin(x/15+phase*7)-rise
            water.addLine(to:CGPoint(x:x,y:y))
            dot(x,y,Double(5+n%3)+6*advance,.white)
            if n%3 == 0 { dot(x,y-9-13*advance,2+2*advance,.white) }
        }
        water.addLine(to:CGPoint(x:450,y:340))
        var sea = g
        sea.opacity = 1-flood*0.31
        sea.fill(water,with:.linearGradient(Gradient(colors:[sky,Color.cyan,ocean]),startPoint:CGPoint(x:0,y:265-max(reach*advance,flood*209)),endPoint:CGPoint(x:0,y:330)))
        for i in 0..<26 {
            let x = Double((i*73)%440)
            let y = 296+Double(i*13%30)-Double(i*37%198)*flood
            rect(x,y,Double(i%4+1)*6,3,1.5,.white.opacity(0.55))
        }
        for var piece in debris { piece.brick(0) }
        if ruined {
            var submerged = g
            submerged.opacity = 0.57*flood
            submerged.translateBy(x:211,y:110)
            submerged.rotate(by:.degrees(-52))
            submerged.pennant(0,0,1.85)
            rect(232,113,49,4,2,.white)
            rect(251,121,39,3,1.5,.white)
            for j in 0..<6 { dot(278+Double(j%2)*10,92-Double(j)*9,Double(j%3+2),.white) }
        }
        if showcase { return }
        if let w = before.next, t == 0 {
            let crest = 284-Double(min(w.power,5))*2
            var curl = Path()
            curl.move(to:.init(x:center-42,y:310))
            curl.addQuadCurve(to:.init(x:center+35,y:crest+5),control:.init(x:center-40,y:crest-8))
            curl.addQuadCurve(to:.init(x:center+41,y:310),control:.init(x:center+26,y:crest+22))
            g.stroke(curl,with:.color(.white),lineWidth:7)
            g.fill(curl,with:.color(deepSea))
            dot(center+35,crest+5,4,.white)
            dot(center+39,crest-3,2,.white)
            g.draw(Text("Power "+String(w.power)).font(roundFont(12)).foregroundColor(.white),at:.init(x:center-2,y:289))
        }
        for k in 0..<5 {
            let x = 44+Double(k)*88
            rect(x-34,298,68,25,13,k == lane ? light : navy.opacity(0.75))
            g.draw(Text("Lane "+String(k+1)).font(roundFont(14)).foregroundColor(k == lane ? navy : .white),at:CGPoint(x:x,y:310))
        }
    }
}
