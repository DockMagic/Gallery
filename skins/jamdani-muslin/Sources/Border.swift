import SwiftUI

struct Pick {
    let row, start, end: CGFloat
    init(_ row: CGFloat, _ start: CGFloat, _ end: CGFloat) {
        self.row = row
        self.start = start
        self.end = end
    }
}

// Seven courses. The unworked centre of the diamond and the two
// alternating leaves are spaces in the extra weft, not painted holes.
enum Buti: Int, CaseIterable {
    case diamond, sprig, flower

    private static let lozenge = [
        Pick(-3,-0.72,0.72), Pick(-2,-1.65,1.65),
        Pick(-1,-2.55,-0.68), Pick(-1,0.68,2.55),
        Pick(0,-3.4,-1.45), Pick(0,1.45,3.4),
        Pick(1,-2.55,-0.68), Pick(1,0.68,2.55),
        Pick(2,-1.65,1.65), Pick(3,-0.72,0.72)
    ]
    private static let leaves = [
        Pick(-3,0.35,1.92), Pick(-2,-0.35,2.4),
        Pick(-1,-2.85,-1.65), Pick(-1,-0.65,1.02),
        Pick(0,-2.85,0.28), Pick(1,-1.6,0.18), Pick(1,1.25,2.8),
        Pick(2,-0.72,2.18), Pick(3,-1.05,0.17)
    ]
    private static let bloom = [
        Pick(-3,-0.94,0.94), Pick(-2,-1.34,1.34),
        Pick(-1,-2.96,-1.48), Pick(-1,-0.64,0.64), Pick(-1,1.48,2.96),
        Pick(0,-3.45,3.45),
        Pick(1,-2.96,-1.48), Pick(1,-0.64,0.64), Pick(1,1.48,2.96),
        Pick(2,-1.34,1.34), Pick(3,-0.94,0.94)
    ]
    var picks: [Pick] {
        switch self {
        case .diamond: Self.lozenge
        case .sprig: Self.leaves
        case .flower: Self.bloom
        }
    }
}

struct Motif {
    let center: CGPoint
    let size: CGSize
    let kind: Buti
    let warm: Bool
    let extra: Bool
    let position: CGFloat

    // Convert only the centre to screen coordinates. The grain, lean and
    // colour order of the picks are identical on opposite edges.
    func courses(_ fold: CGFloat, _ stage: CGFloat) -> [CGRect] {
        let pitch = size.height/7
        let rise = pitch*(1-0.32*fold)
        let lean = 0.34+0.30*fold
        let scale = size.width/7
        let passes = kind.picks
        return passes.enumerated().compactMap { i,pick in
            let amount = clamp(stage*CGFloat(passes.count)-CGFloat(i))
            guard amount>0 else { return nil }
            let x = center.x+(pick.start-lean*pick.row)*scale
            let y = center.y+(pick.row-0.48)*rise + pitch*fold
            return CGRect(x:x,y:y,width:(pick.end-pick.start)*scale*amount,height:rise*0.96)
        }
    }

    func draw(_ g: inout GraphicsContext, fold: CGFloat = 0, phase: CGFloat = 1) {
        guard phase>0 else { return }
        var thread = g
        thread.opacity *= clamp(phase*3)
        let growth = extra ? clamp(phase*1.35) : 1
        let fill = courses(fold,growth)
        var backing = Path(), cotton = Path(), heart = Path()
        for (i,r) in fill.enumerated() {
            backing.addRect(r.insetBy(dx:-0.38,dy:-0.34))
            if kind == .flower && i == 5 {
                heart.addRect(r)
            } else {
                cotton.addRect(r)
            }
        }
        let dye = extra ? clamp((phase-0.42)/0.58) : 0
        let top = extra ? Color(red:1-0.22*dye,green:1-0.51*dye,blue:1-0.84*dye)
                        : (warm ? gold : .white)
        thread.fill(backing,with:.color(threadGold.opacity(extra ? 0.95 : 0.84)))
        thread.fill(cotton,with:.color(top))
        thread.fill(heart,with:.color(warm || extra ? ivory : gold))
    }
}

struct Band {
    let width, height, breadth: CGFloat
    let side: Bool
    var square: Bool { !side && width <= 1.13*height }
    var short: Bool { side && width < 0.91*height }
    var generous: Bool { breadth >= 72 }
    var narrowChart: Bool { side && width > height*1.08 && width < height*1.26 }
    var innerSeam: CGFloat { side ? (generous ? 7.48 : 4.84) : 7.68 }
    var outerSeam: CGFloat {
        if side && (!generous || narrowChart) { return breadth-7.6 }
        return breadth-(short ? 9.44 : 10.85)
    }

    static func stitch(_ progress: CGFloat, _ position: CGFloat) -> CGFloat {
        clamp((progress-0.76*position)/0.24)
    }

    // The preview stops after the last complete buti at the shuttle.
    static func phase(_ progress: CGFloat, _ position: CGFloat, preview: Bool) -> CGFloat {
        if preview { return progress>0 && position<=progress ? 1 : 0 }
        return stitch(progress,position)
    }

    func columns() -> [CGFloat] {
        if square && !generous { return [0,width] }
        let span = max(0,width-(square ? 2 : (side ? 4 : 9)))
        let intervals = max(1,Int((span/8.25).rounded()))
        let pitch = min(9,max(7.2,span/CGFloat(intervals)))
        let start = (width-CGFloat(intervals)*pitch)/2
        return (0...intervals).map { start+CGFloat($0)*pitch }
    }

    func motifs(_ loom: Loom, _ index: Int) -> [Motif] {
        var result: [Motif] = []
        let columns = columns()
        func add(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ kind:Buti,
                 _ warm:Bool,_ extra:Bool,_ position:CGFloat) {
            let center = loom.screen(x,y)
            result.append(Motif(center:center,size:CGSize(width:w,height:h),kind:kind,
                                warm:warm,extra:extra,position:clamp(position)))
        }
        for outer in [false,true] {
            let offset = index+(outer ? 1 : 0)
            func cross(_ distance: CGFloat) -> CGFloat { outer ? breadth-distance : distance }
            for (i,x) in columns.enumerated() {
                let corner = i == 0 || i == columns.count-1
                let phase = x/max(1,width)
                let extra = !corner && i%2==1
                let kind = Buti.allCases[(i/2+offset+(extra ? 1 : 0))%3]
                let warm = (i/2+offset)%3 == 1
                if square && generous {
                    let distance = min(x,width-x)
                    if distance>width*0.22 && outer { continue }
                    let y: CGFloat = outer ? 7 : 3.85
                    add(x,cross(y),6.3,5.2,kind,warm,extra,phase)
                } else if square {
                    add(x,cross(outer ? 6.23 : 3.45),5.2,4.3,.diamond,warm,false,phase)
                    let edge = i == 0 ? -1.85 : width+1.85
                    add(edge,cross(outer ? 9.95 : 8.55),3.14,3.68,.diamond,false,true,i == 0 ? 0.24 : 0.76)
                } else if side && generous {
                    let slim = outer && narrowChart && !corner
                    let d: CGFloat = outer ? (slim ? 5.8 : (short ? 6.9 : 7.56)) : 4
                    let w: CGFloat = slim ? 3.1 : (short && outer ? 4.3 : (extra ? 5.65 : 6.05))
                    add(x,cross(d),w,6.45,kind,warm,extra,phase)
                } else if side {
                    if short && !corner && (outer || min(x,width-x)>10) { continue }
                    let d: CGFloat = outer ? (corner ? 7.1 : 5.68) : (corner ? 3.55 : 2.43)
                    let w: CGFloat = corner ? (short ? 4.6 : 5.75) : (outer ? 3.0 : 3.8)
                    if !corner && outer && width>1.08*height && min(x,width-x)>14 { continue }
                    add(x,cross(d),w,corner ? 5.25 : 6.75,corner ? .diamond : kind,
                        warm,extra,phase)
                } else {
                    let narrow = !generous && outer && width-x<40
                    let y: CGFloat = outer ? (narrow ? 6.54 : 7.48) : 3.97
                    add(x,cross(y),extra ? 6.15 : 7.45,narrow ? 4.15 : 6.0,kind,warm,extra,phase)
                }
            }
        }
        if side {
            for far in [false,true] {
                let repeats = generous ? 3 : 2
                for k in -repeats...repeats {
                    if generous {
                        if short && abs(k)<3 { continue }
                        let y = breadth/2+CGFloat(k)*8
                        let x: CGFloat = short ? 1 : 2.45
                        let pos = (far ? 0.83 : 0.01)+CGFloat(k+3)*0.026
                        add(far ? width-x : x,y,5.9,5.45,Buti.allCases[(k+3+index)%3],
                            k==0,short || k%2 == 0,pos)
                        continue
                    }
                    if short && abs(k) != 2 { continue }
                    let y = breadth/2+CGFloat(k)*8
                    guard y>=10 && y<=breadth-10 else { continue }
                    let x: CGFloat = short ? -1.18 : 1.75
                    let extra = short || k%2 != 0
                    let pos = (far ? 0.83 : 0.01)+CGFloat(k+2)*0.04
                    add(far ? width-x : x,y,short ? 4.2 : 6.1,short ? 3.65 : 4.9,
                        short ? .diamond : Buti.allCases[(k+2+index)%3],k == 0,extra,pos)
                }
            }
        }
        return result
    }
}

struct Border: View, Animatable {
    let loom: Loom
    let tile: CGRect
    let index: Int
    let preview: Bool
    var progress, pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(progress,pressure) }
        set {
            progress = newValue.first
            pressure = newValue.second
        }
    }

    var body: some View {
        Canvas { g,_ in
            let band = Band(width:tile.width,height:tile.height,breadth:loom.breadth,side:loom.side)
            g.translateBy(x:loom.side ? 0 : 4,y:loom.side ? 4 : 0)
            if band.square {
                for y in [CGFloat(0.86), loom.breadth-4.57] {
                    rule(&g,point(0,y),point(tile.width,y),threadGold.opacity(0.66),0.45)
                }
            } else {
                let near = band.innerSeam
                let far = band.outerSeam
                if loom.side && !band.short {
                    for u in [CGFloat(5.4),tile.width-5.4] {
                        rule(&g,loom.screen(u,near),loom.screen(u,far),threadGold.opacity(0.65),0.45)
                    }
                }
                for d in [near,far] {
                    rule(&g,loom.screen(0,d),loom.screen(tile.width,d),threadGold.opacity(0.66),0.45)
                }
            }
            for m in band.motifs(loom,index) {
                let phase = m.extra ? Band.phase(progress,m.position,preview:preview) : 1
                m.draw(&g,fold:pressure,phase:phase)
            }
        }
    }
}
