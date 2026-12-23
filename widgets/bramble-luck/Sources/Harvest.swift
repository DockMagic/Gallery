import SwiftUI

extension Ink {
    func jar(_ n: Int, open: Bool = false) {
        let glass = Color(ink:0xb7d6c3)
        let shine = Color(ink:0xfff9df)
        let body = Path { p in
            p.move(to:.init(x:-41,y:8))
            p.addLine(to:.init(x:41,y:8))
            p.addQuadCurve(to:.init(x:49,y:23),control:.init(x:40,y:16))
            p.addQuadCurve(to:.init(x:54,y:38),control:.init(x:54,y:27))
            p.addLine(to:.init(x:54,y:113))
            p.addQuadCurve(to:.init(x:40,y:127),control:.init(x:54,y:126))
            p.addQuadCurve(to:.init(x:-40,y:127),control:.init(x:0,y:132))
            p.addQuadCurve(to:.init(x:-54,y:113),control:.init(x:-54,y:126))
            p.addLine(to:.init(x:-54,y:38))
            p.addQuadCurve(to:.init(x:-49,y:23),control:.init(x:-54,y:27))
            p.addQuadCurve(to:.init(x:-41,y:8),control:.init(x:-40,y:16))
        }
        oval(1,125,57,7,.pine.opacity(0.44))
        paint(body,glass.opacity(0.9),.pine,fine ? 2.8 : 4.2)
        paint(box(-46,28,92,94,12),shine.opacity(0.4))
        stroke([37,20,48,32,48,112,42,121,-36,122],.pine.opacity(0.42),5)
        oval(0,9,41,7,.pine)
        if n > 0 {
            if fine {
                for i in 0..<min(64,n) {
                    let x = Double(i%8)*11.4-40+sin(Double(i)*34)*1.2
                    let y = 112-Double(i/8)*11.4+cos(Double(i)*5)*1.6
                    berry(x,y,13.3,Double((i*37)%86)-43)
                }
                if n > 64 {
                    paint(box(-26,59,52,25,8),.paper,.brass,1.5)
                    label("+\(n-64)",0,71,16,.mulberry)
                }
            } else {
                if n <= 4 {
                    for i in 0..<n { berry(Double(i)*22-33,107,24,Double(i)*21-30) }
                } else {
                    let level = min(89,10+pow(Double(n)/504,0.4)*79)
                    paint(box(-46,120-level,92,level,9),.mulberry)
                    for row in 0...Int((level-10)/18) {
                        for col in 0..<4 {
                            let x = -33+Double(col)*22+2*cos(Double(row*4+col))
                            let y = 120-level+Double(row*18)+sin(x)*2
                            berry(x,y,24,Double((row*29+col*21)%86)-43)
                        }
                    }
                }
            }
        }
        line(curve(-47,39,-47,18,-27,29,-34,12),shine,4)
        stroke([-47,45,-47,98],shine,fine ? 4 : 6)
        stroke([-41,50,-41,77],shine.opacity(0.6),1.8)
        stroke([48,51,48,96],shine.opacity(0.8),2.6)
        line(curve(-47,113,-45,126,-3,122,28,124),shine,2.7)
        paint(box(-45,8,90,8,3),glass,.pine,2.4)
        stroke([-38,11,23,11],shine,2)
        if open {
            oval(0,4,45,7,.pine,glass,3)
            return
        }
        paint(box(-48,-5,96,17,5),Color(ink:0xca8133),.mulberry,2.7)
        paint(box(-46,-4,92,6,3),Color(ink:0xffda80))
        for j in 0..<14 {
            let x = Double(j)*6.6-43
            stroke([x,2,x,8],Color(ink:0x77432a),1.5)
            stroke([x+2,2,x+2,6],.paper,1)
        }
        stroke([-41,-2,25,-2],shine,1.5)
    }

    // Linen bib, neck tape, waist ties and a separately layered gingham pocket.
    func apron(_ n: Int) {
        let linen = Color(ink:0xffe6af)
        let dye = Color(ink:0xb94731)
        let seam = Color(ink:0x692d28)
        let loop = curve(-22,-43,-28,-95,28,-95,22,-43)
        line(loop,seam,9)
        line(loop,dye,5.4)
        line(loop,.paper.opacity(0.9),1.5)
        for side in [false,true] {
            let half = at(0,0,1,0,mirror:side)
            let tie = half.curve(43,-5,84,-8,49,19,70,32)
            half.line(tie,seam,10)
            half.line(tie,dye,7)
            half.line(tie,linen,1.3)
        }
        let fabric = path([-27,-52,27,-52,30,-28,37,-14,48,-8,59,69,41,74,25,72,9,76,-9,74,-29,76,-59,70,-48,-8,-37,-14,-30,-28,-27,-52])
        paint(fabric,linen,seam,2.7)
        var weave = self
        weave.c.clip(to:fabric)
        for i in -5...5 {
            let d = Double(i*12)
            weave.stroke([d,-55,d,78],dye.opacity(0.4),6)
            weave.stroke([-60,d,60,d],dye.opacity(0.43),6)
        }
        for side in [false,true] {
            let p = at(0,0,1,0,mirror:side)
            p.oval(20,-45,3.4,3.4,.brass,seam,1.4)
            p.paint(p.path([35,0,51,70,37,72]),seam.opacity(0.23))
        }
        paint(box(-49,-9,98,11,3),dye,seam,2)
        stroke([-46,-6,46,-6],linen.opacity(0.8),1.5)
        line(curve(-55,65,-21,72,29,68,55,65),dye,4)
        oval(0,26,40,9,seam)
        for i in 0..<min(15,n) {
            let xx = Double(i%5)*14-28
            berry(xx,25-Double(i/5)*10+cos(Double(i))*1.4,16,Double((i*23)%80)-40)
        }
        let pocket = path([-41,23,0,29,41,23,39,50,25,61,-25,61,-39,50,-41,23])
        paint(pocket,dye,seam,2.4)
        stroke([-39,26,0,32,39,26],linen,3)
        c.stroke(path([-36,32,-35,48,-24,57,24,57,35,48,36,32]),with:.color(linen),style:StrokeStyle(lineWidth:1.5,dash:[3,2]))
        if n > 15 && fine { label("+\(n-15)",0,44,15,.paper) }
        else { flower(0,44,0.9) }
    }
    func sack(_ card: Int?, lift: Double, remaining: Int, refill: Double?) {
        oval(0,46,39,6,.pine.opacity(0.62))
        oval(0,-8,27,9,.mulberry)
        let gold = Color(ink:0xdca247)
        if let refill, refill > 0 && refill < 1 {
            // The back of the returning deck slips behind the front of the bag.
            var stack = self
            stack.c.clip(to:box(-38,-117,76,110,0))
            for i in 0..<3 {
                let offset = Double(i-1)
                let slip = min(1,max(0,refill*1.25-0.125*Double(i)))
                let card = stack.at(offset*5,-65+93*slip*slip,1,offset*(14-9*slip))
                card.paint(card.box(-17,-20,34,40,3),.paper,.mulberry,1.7)
                card.paint(card.box(-14,-17,28,34,2),.pine,.brass,1)
                card.flower(0,0,0.82)
            }
        }
        if let card {
            var cardLayer = self
            cardLayer.c.clip(to:box(-35,-145,70,138,0))
            let p = cardLayer.at(0,20-124*lift,1,-12+20*lift)
            p.paint(box(-22,-27,44,54,4),.paper,.mulberry,2.3)
            p.line(box(-18,-23,36,46,3),.brass,1.3)
            if card == 0 { p.cloud(0,0,0.42) }
            else {
                p.berry(0,-9,18,-8)
                p.label("+\(card)",0,11,17,.mulberry)
            }
        }
        paint(path([-28,-10,-9,-5,10,-7,28,-11,19,3,31,20,33,34,26,43,4,46,-23,44,-32,37,-32,24,-20,4,-28,-10]),gold,.mulberry,2.3)
        stroke([-16,5,-25,23,-24,35],.paper.opacity(0.7),3)
        stroke([16,4,26,24,24,35,8,42],.mulberry.opacity(0.32),5)
        stroke([-21,2,20,0,31,14],.mulberry,4.5)
        stroke([-21,1,20,-1,31,13],.paper,1.8)
        if fine && remaining >= 0 {
            label("\(remaining)",0,19,18,.mulberry)
            label("cards",0,33,11,.mulberry)
        }
    }
}

struct Harvest: View {
    let table: Table
    let time: Date
    var miniature = false
    var body: some View {
        Canvas { ctx,size in
            let scale: Double = min(Double(size.width)/400,Double(size.height)/210)
            var p = Ink(c:ctx,fine:!miniature).at((Double(size.width)-400*scale)/2,(Double(size.height)-210*scale)/2,scale)
            if miniature {
                p.c.clip(to:p.box(0,0,400,210,33))
                p.fields()
            }
            render(p)
        }
    }
    func render(_ p: Ink) {
        let game = table.game
        let f = table.flight
        let t = f?.elapsed(time) ?? 10
        let before = f?.before ?? HarvestCounts(game)
        func ramp(_ start:Double,_ length:Double) -> Double { min(1,max(0,(t-start)/length)) }
        func ease(_ v:Double) -> Double { v*v*(3-2*v) }
        let pouring: Bool
        if case .home = f?.move { pouring = true } else { pouring = false }
        let storm: Bool
        if case .rain = game.recent { storm = true } else { storm = false }
        let incoming = f?.move == .cloud || storm
        let wet = pouring ? (before.warning ? 1-ease(ramp(0.4,0.6)) : 0) :
            (storm || game.warning ? (incoming ? ease(ramp(0,0.5)) : 1) : 0)
        if !miniature { p.fields() }
        if wet > 0 {
            let sky = p.at(400*(1-wet),0)
            let base = storm ? 0.38 : 0.21
            sky.c.fill(sky.box(0,0,400,210,0),with:.linearGradient(Gradient(colors:[Color(ink:0x263244).opacity(base+0.2),Color(ink:0x606676).opacity(base)]),startPoint:.zero,endPoint:CGPoint(x:0,y:210)))
            if !storm { p.cloud(133+310*(1-wet),43,1.23) }
            else { p.cloud(271+184*(1-wet),42,1.56) }
        }
        if storm { p.cloud(133,43,1.23) }
        if !miniature {
            p.at(0,0).sprig()
            p.at(400,0,1,0,mirror:true).sprig()
        }
        var jar = game.jar
        var pocket = game.apron
        var tip = 0.0
        var spill = 0.0
        var transit: [(Double,Double,Double,Double)] = []
        if case .pick(let n) = f?.move {
            pocket = before.apron
            for i in 0..<n {
                let v = ramp(0.06+Double(i)*0.05,0.5)
                if v >= 1 { pocket += 1 }
                else if v > 0 {
                    let target = 272+Double((before.apron+i)%5)*14
                    let x = (282+Double(i)*16)*(1-v)+target*v
                    transit.append((x,33+108*v*v,miniature ? 39 : 22,115*v))
                }
            }
        } else if pouring {
            tip = Pour.tilt(at:t)*(1-ease(ramp(0.77,0.28)))
            jar = before.jar
            pocket = before.apron
            for i in 0..<before.apron {
                let start = 0.12+Double(i)/Double(max(1,before.apron))*0.32
                let v = ramp(start,0.48)
                if v > 0 { pocket -= 1 }
                if v == 1 { jar += 1 }
                else if v > 0 {
                    let point = Pour.position(v, launch:start, index:i, jarCount:before.jar)
                    transit.append((point.x,point.y,miniature ? 34 : 15,180*v))
                }
            }
        } else if case .rain(let lost) = f?.move {
            spill = ease(ramp(0.34,0.28))*(1-ease(ramp(0.82,0.28)))
            pocket = lost
            for i in 0..<lost {
                let v = ramp(0.45+0.17*Double(i)/Double(max(1,lost)),0.4)
                if v > 0 { pocket -= 1 }
                if v > 0 && v < 1 {
                    let x = 323+sin(Double(i)*12.4)*29-70*v
                    transit.append((x,105+119*v*v,miniature ? 36 : 18,220*v))
                }
            }
        }
        let card: Int? = {
            switch game.recent {
            case .pick(let n): return n
            case .cloud, .rain: return 0
            default: return nil
            }
        }()
        if !miniature || f != nil {
            let refill = (pouring || storm) && f != nil ? ramp(0.55,0.46) : nil
            let count = (refill ?? 1) < 1 ? max(0,before.left-(storm ? 1 : 0)) : game.left
            p.at(200,149).sack(card,lift:ease(ramp(0,0.3)),remaining:game.empty ? -1 : count,refill:refill)
        }
        let jarInk = p.at(100,65,miniature ? 1.04 : 1)
        jarInk.jar(jar,open:pouring && t < 0.94)
        p.at(300-47*tip,117-42*tip-23*spill,1,-65*tip-82*spill).apron(pocket)
        for (x,y,s,a) in transit {
            p.berry(x,y,s,a)
        }
        if pouring && t < 0.94 {
            jarInk.line(jarInk.curve(-44,4,-23,15,25,15,44,4),.pine,5)
            jarInk.line(jarInk.curve(-44,3,-23,14,25,14,44,3),.paper,2)
        }
        if storm {
            for i in 0..<34 {
                let start = 0.31+Double(i%7)*0.029
                let v = f == nil ? Double((i*31)%37)/37 : ramp(start,0.6)
                if v > 0 && v < 1 {
                    let x = 66+Double((i*79)%281)-30*v
                    let y = 56+130*v
                    if x > 161 && x < 240 && y > 132 { continue }
                    p.stroke([x,y,x-4,y+12],Color(ink:0x364b62),miniature ? 6 : 2.8)
                    p.stroke([x+1,y,x-3,y+11],.paper.opacity(0.9),miniature ? 3 : 1.3)
                }
            }
        }
        if !miniature { p.flecks(400,210,1050) }
    }
}

// The release point rides with the apron. The arc clears the shoulder of the
// glass, then the berry falls vertically through the mouth to its place.
enum Pour {
    static func tilt(at t:Double) -> Double {
        let v = max(0,min(1,t/0.32))
        return v*v*(3-2*v)
    }
    static func position(_ v:Double, launch:Double, index:Int, jarCount:Int) -> CGPoint {
        let tilt = tilt(at:launch)
        let a = 65*tilt*Double.pi/180
        let jitter = sin(Double(index)*32)
        let x = 300-47*tilt+25*sin(a)+jitter*14
        let y = 117-42*tilt+25*cos(a)-jitter*6
        let slot = min(63,max(0,jarCount+index))
        let mouth = 100+20*jitter
        if v < 0.75 {
            let r = v/0.75
            let arch = 4*r*(1-r)
            return CGPoint(x:x+(mouth-x)*r-arch*17,
                           y:y+(65-y)*r-arch*(45+(y-88)*0.33))
        }
        let d = (v-0.75)*4
        let dx = 60+Double(slot%8)*11.4
        let dy = 177-Double(slot/8)*11.4
        return CGPoint(x:mouth+(dx-mouth)*d,y:65+(dy-65)*d)
    }
}
