import SwiftUI

enum Assembly {
    static let duration = 0.8
    static func lift(_ index: Int, of count: Int, at phase: Double) -> Double {
        let span = min(0.56, max(0.24, 2.1 / Double(count)))
        let delay = (1 - span) * Double(index) / Double(max(1, count - 1))
        let t = max(0, min(1, (phase - delay) / span))
        return t * t * (3 - 2 * t)
    }
}

// Each witness line, slash and caption follows the moving end of its dimension.
struct DimensionProgress {
    let phase: Double
    private func segment(_ from: Double, _ to: Double) -> CGFloat {
        let t = min(1,max(0,(phase-from)/(to-from)))
        return CGFloat(t*t*(3-2*t))
    }
    var run: CGFloat { segment(0.04,0.68) }
    var height: CGFloat { segment(0.12,0.92) }
    var leader: CGFloat { segment(0.28,0.82) }
    var runStart: CGFloat { segment(0.04,0.13) }
    var runEnd: CGFloat { segment(0.68,0.76) }
    var heightStart: CGFloat { segment(0.12,0.21) }
    var heightEnd: CGFloat { segment(0.92,1) }
}

struct SectionFit {
    let run: CGFloat
    let height: CGFloat
    let figure: CGFloat
    let exact: Bool
    let count: Int
    let reserve: CGFloat
    let deck: CGFloat

    init(flight: Flight, width: CGFloat, height limit: CGFloat, detailed: Bool, full: Bool) {
        let n = flight.steps
        let capacity = detailed ? max(40,Int(min(width/6,limit/3.5))) :
            full ? max(30,Int(min(width/2.5,limit/1.5))) : max(2,Int(min(width/1.8,limit/0.78)))
        count = min(n,capacity)
        reserve = !detailed && full && n > count ? (n > 99 ? 29 : 22) : 0
        let usable = width - reserve
        deck = detailed ? 27 : min(7,usable*0.14)
        let mmRun = CGFloat(flight.run), mmRise = CGFloat(flight.height)
        let scale = min(limit / max(mmRise,1750), (usable-deck) / (mmRun+1120))
        // Suppress the figure on tiny or schematic tiles instead of inventing a scale.
        exact = (detailed || full) && scale*mmRun >= (detailed ? 40 : 4) &&
            scale*mmRise >= (detailed ? 12 : 3) && scale*1750 >= (detailed ? 12 : 5)
        figure = exact ? 1750*scale : 0
        if exact {
            run = mmRun * scale
            height = mmRise * scale
        } else {
            let area = max(4,usable-deck)
            run = min(area, max(area*0.56,limit*mmRun/mmRise))
            height = min(limit,max(limit*0.55,area*mmRise/mmRun))
        }
    }
}

struct StairDrawing: View {
    let draft: Draft?
    var detailed = false
    var preview = false
    var full = false
    var previewPhase = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        if let draft, let plan = draft.plan {
            Building(flight:plan.active, detailed:detailed, full:full, animate: !preview && !reduce, still:preview ? previewPhase : 1)
                .id([draft.height,draft.length,draft.preferred,String(plan.chosen)])
        } else {
            Sketch(detailed:detailed)
        }
    }
}

private struct Building: View {
    let flight: Flight
    let detailed: Bool
    let full: Bool
    let animate: Bool
    let still: Double
    @State private var built = false
    var body: some View {
        SectionDrawing(flight:flight,detailed:detailed,full:full,phase: built || !animate ? still : 0)
            .onAppear {
                if animate { withAnimation(.linear(duration: Assembly.duration)) { built = true } }
            }
    }
}

private struct SectionDrawing: View, Animatable {
    let flight: Flight
    let detailed: Bool
    let full: Bool
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            guard w >= 8, h >= 6 else { return }
            let glyph = h < 16
            let tiny = h < 22 || w < 36
            let floor = h - (detailed ? 40 : glyph ? 0.7 : tiny ? 1.6 : 5)
            let availH = floor - (detailed ? 15 : glyph ? 0.6 : tiny ? 1.6 : 4)
            let drawingW = w - (detailed ? 78 : tiny ? 3 : 9)
            let n = flight.steps
            let fit = SectionFit(flight:flight,width:drawingW,height:availH,detailed:detailed,full:full)
            let reserve = fit.reserve, extra = reserve > 0
            let run = fit.run, height = fit.height, upperDeck = fit.deck
            let bodyH = fit.figure, personSpace = bodyH*0.63
            let shown = fit.count
            let progress = DimensionProgress(phase:phase)
            let step = run / CGFloat(shown-1)
            let rise = height / CGFloat(shown)
            let left = (w - run - personSpace - upperDeck - (detailed ? 40 : reserve))*0.5
            let start = left + personSpace
            let end = start+run
            let top = floor-height
            let edge: CGFloat = detailed ? 1.45 : tiny ? 0.55 : 0.95
            let thick = min(rise*0.34,detailed ? 5.2 : 2.3)
            let depth = min(step*0.32, rise*0.52, detailed ? 12 : 2.2)
            let back = min(depth*0.55,rise*0.24)
            if fit.exact { c.carpenter(left+bodyH*0.22,floor,bodyH) }
            if !tiny && !extra {
                for x in stride(from:left,through:end+upperDeck,by:detailed ? 6.5 : 4.5) {
                    let a: CGFloat = detailed ? 5 : 2
                    c.line([(x,floor+1),(x-a,floor+1+a)],.ink.opacity(0.56),0.8)
                }
            }
            c.line([(max(1,left-9),floor),(min(w-reserve-1,end+upperDeck+8),floor)],.ink,edge)
            if detailed {
                c.dimensions(start,end,floor,top,upperDeck,flight,phase:phase)
                if !fit.exact || n > shown {
                    c.note("Schematic",58,h-10,11,ink:.rust)
                } else {
                    c.note("1.75 m",max(41,left+bodyH*0.22),h-10,11,ink:.rust)
                }
                if run >= 170 && height >= 95 && shown >= 5 && shown == n {
                    let j = CGFloat(max(1,(shown-1)/3))
                    let cx = start+(j+0.45)*step
                    let cy = floor-(j+1)*rise-6
                    let u = start+3
                    let path = c.outline([(u,52),(cx,52),(cx,cy)])
                    c.stroke(path.trimmedPath(from:0,to:progress.leader),with:.color(.rust),lineWidth:1.1)
                    if progress.leader == 1 {
                        c.note("Rise  "+Measure.label(flight.rise)+" mm",u+48,24,12,ink:.rust)
                        c.note("Going "+Measure.label(flight.going)+" mm",u+48,40,12,ink:.rust)
                        c.dot(cx,cy,2.5,.rust)
                    }
                }
            } else if full && h >= 38 && !extra {
                let x = end+upperDeck+2
                if progress.height > 0 {
                    c.line([(x,floor),(x,floor-height*progress.height)],.rust,0.95)
                }
                for (v,t) in [(floor,progress.heightStart),(top,progress.heightEnd)] where t > 0 {
                    c.line([(x-1.8,v+1.4),(x-1.8+3.6*t,v+1.4-2.8*t)],.rust,1)
                }
            }
            let profile = !glyph && (rise < 1.8 || step < 2.8 || (full && shown >= 20))
            var teeth = Path()
            for i in 0..<shown {
                let t = Assembly.lift(i,of:shown,at:phase)
                guard t > 0 else { continue }
                let x = start + CGFloat(i)*step
                let y = floor - CGFloat(i+1)*rise*CGFloat(t)
                let last = i == shown-1
                let width = last ? upperDeck : step
                if profile {
                    if i == 0 { teeth.move(to:CGPoint(x:x,y:floor)) }
                    teeth.addLine(to:CGPoint(x:x,y:y))
                    teeth.addLine(to:CGPoint(x:x+width,y:y))
                    continue
                }
                let base = min(floor,y+rise)
                let heel = min(floor,y+rise*1.78)
                let toe = min(floor,y+(last ? rise*1.45 : rise*0.78))
                // At glyph size leave a crisp vertical edge between successive nosings.
                if glyph {
                    c.piece([(x,y),(x+width+0.22,y),(x+width+0.22,floor),(x,floor)],.ink)
                    continue
                }
                if tiny {
                    c.piece([(x,y),(x+width,y),(x+width,min(floor,y+rise)),(x,min(floor,y+rise*2.3))],.ink)
                    if rise >= 1.5 { c.line([(x,y),(x+width,y)],.rust,0.7) }
                    continue
                }
                c.piece([(x,y),(x+width,y),(x+width,toe),(x,heel)],.ink)
                if !tiny {
                    c.piece([(x+edge,y+thick),(x+width,y+thick),(x+width,min(toe,y+rise*0.48)),(x+edge,min(heel,y+rise*1.48))],.ochre)
                    c.line([(x,y),(x,base)],.ink,edge)
                    if width > 6 && rise > 5 && y+rise < floor+0.1 {
                        c.dot(x+width*0.33,y+rise*0.7, min(2.3,rise*0.15),.ink)
                        c.dot(x+width*0.33,y+rise*0.67,min(1.05,rise*0.065),.chalk)
                    }
                }
                let nose = min(step*0.12,detailed ? 3 : 1)
                c.piece([(x-nose,y),(x+depth-nose,y-back),(x+width+depth,y-back),(x+width,y)],.chalk,edge:edge*0.72)
                c.piece([(x-nose,y),(x+width,y),(x+width,min(floor,y+thick)),(x-nose,min(floor,y+thick))],.rust,edge:edge*0.7)
                if detailed && width > 11 {
                    c.line([(x+1,y+thick*0.3),(x+width-1,y+thick*0.3)],.ochre,1)
                    c.line([(x+depth,y-back*0.5),(x+width-2,y-back*0.5)],.rust.opacity(0.48),0.7)
                }
            }
            if profile {
                c.stroke(teeth,with:.color(.ink),style:StrokeStyle(lineWidth:max(0.85,min(1.65,rise*0.8)),lineJoin:.miter))
            }
            if n > shown && (detailed || extra) {
                let a = "+\(n-shown)"
                let x = detailed ? w-86 : w-reserve/2
                let y = detailed ? h-15 : h/2
                c.draw(Text(a).font(.system(size:11,weight:.bold).width(.condensed)).foregroundColor(.ink),at:CGPoint(x:x,y:y))
            }
        }
    }
}

extension GraphicsContext {
    func dimensions(_ a: CGFloat,_ b: CGFloat,_ floor: CGFloat,_ top: CGFloat,_ deck: CGFloat,_ f: Flight,phase: Double) {
        let p = DimensionProgress(phase:phase)
        let x = b+deck+17, y = floor+18
        let light = Color.ink.opacity(0.65)
        if p.run > 0 {
            line([(a-4,y),(a-4+(b-a+8)*p.run,y)],.ink,1.1)
        }
        for (u,t) in [(a,p.runStart),(b,p.runEnd)] where t > 0 {
            line([(u,floor+7),(u,floor+7+15*t)],light,0.9)
            line([(u-3,y+4),(u-3+6*t,y+4-8*t)],.rust,2)
        }
        if p.runEnd == 1 {
            note("Total run " + Measure.label(f.run) + " mm",max(166,(a+b)/2),y+11)
        }
        if p.height > 0 {
            line([(x,floor+4),(x,floor+4-(floor-top+8)*p.height)],.ink,1.1)
        }
        for (v,t) in [(floor,p.heightStart),(top,p.heightEnd)] where t > 0 {
            line([(b+deck+6,v),(b+deck+6+16*t,v)],light,1)
            line([(x-3,v+4),(x-3+6*t,v+4-8*t)],.rust,2)
        }
        guard p.heightEnd == 1 else { return }
        var g = self
        g.translateBy(x:x+14,y:min(floor-50,(floor+top)/2))
        g.rotate(by:.degrees(-90))
        g.note("Height " + Measure.label(f.height) + " mm",0,0)
    }
}

struct Sketch: View {
    let detailed: Bool
    var body: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            let s = min(w/1.42,h)
            let a = (w-s*1.2)*0.5, y = (h+s*0.75)*0.5
            let r = s*0.18, t = s*0.27
            let weight: CGFloat = detailed ? 2 : 1.2
            var shape: [XY] = [(a,y)]
            for i in 0..<4 {
                let x = a+CGFloat(i)*t, y1 = y-CGFloat(i+1)*r
                shape.append((x,y1))
                shape.append((x+t,y1))
            }
            c.line(shape,.ink,weight)
            c.line([(a,y),(a+t*0.8,y),(a+4*t,y-3.2*r),(a+4*t,y-4*r)],.ink,weight,dash: detailed ? [4,3] : [])
            c.line([(a-0.06*s,y),(a+1.15*s,y)],.ink.opacity(0.6),weight*0.7)
            if s > 25 {
                c.line([(a-0.04*s,y-r*1.4),(a+t*2.55,y-4*r)],.rust,weight*0.7,dash:[3,2])
                c.pencil(a+0.68*s,y-0.19*s,0.61*s,-33)
            }
        }
    }
}
