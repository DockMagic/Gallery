import SwiftUI

let ink = Color(red:0.055,green:0.135,blue:0.24)
let paper = Color(red:1,green:0.942,blue:0.795)
let scarlet = Color(red:0.965,green:0.238,blue:0.16)
let honey = Color(red:1,green:0.685,blue:0.045)
let ash = Color(white:0.62)

func motif(_ g:GraphicsContext,_ x:Double,_ y:Double,_ r:Double,_ kind:Kind,_ angle:Double = 0) {
    var p = Path()
    let stone = kind == .stone
    for i in 0..<(stone ? 7 : 10) {
        let a = angle + Double(i)*2*Double.pi/(stone ? 7:10)
        let radius = r*(stone ? 0.83 : i%2 == 0 ? 1:0.46)
        let vertex = CGPoint(x:x+sin(a)*radius,y:y-cos(a)*radius)
        if i == 0 { p.move(to:vertex) } else { p.addLine(to:vertex) }
    }
    p.closeSubpath()
    g.fill(p,with:.color(stone ? ash : kind == .gold ? honey : paper))
    if stone {
        g.fill(Path(ellipseIn:CGRect(x:x-r*0.46,y:y-r*0.4,width:r*0.55,height:r*0.4)),with:.color(ink.opacity(0.45)))
    }
}

func canopy(_ ctx:GraphicsContext,_ x:Double,_ y:Double,_ width:Double,_ round:Round? = nil) {
    var g = ctx
    g.translateBy(x:x,y:y)
    g.scaleBy(x:width/120,y:width/120)
    var handle = Path()
    handle.move(to:.zero)
    handle.addLine(to:CGPoint(x:0,y:-40))
    handle.addCurve(to:CGPoint(x:22,y:-40),control1:CGPoint(x:0,y:-56),control2:CGPoint(x:22,y:-56))
    g.stroke(handle,with:.color(paper),style:StrokeStyle(lineWidth:round == nil ? 7:4,lineCap:.round))
    var bowl = Path()
    bowl.move(to:CGPoint(x:-60,y:-6))
    for i in [-40,0,40] {
        bowl.addQuadCurve(to:CGPoint(x:i+20,y:-6),control:CGPoint(x:i,y:8))
    }
    bowl.addCurve(to:CGPoint(x:-60,y:-6),control1:CGPoint(x:51,y:55),control2:CGPoint(x:-51,y:55))
    g.fill(bowl,with:.color(scarlet))
    var panel = Path()
    panel.move(to:CGPoint(x:-20,y:-6))
    panel.addQuadCurve(to:CGPoint(x:20,y:-6),control:CGPoint(x:0,y:8))
    panel.addCurve(to:CGPoint(x:-20,y:-6),control1:CGPoint(x:18,y:55),control2:CGPoint(x:-18,y:55))
    g.fill(panel,with:.color(Color(red:0.78,green:0.105,blue:0.09)))
    g.fill(Path(ellipseIn:CGRect(x:-3,y:37,width:6,height:7)),with:.color(scarlet))
    guard let round else { motif(g,-25,-23,23,.gold,-0.17); return }
    let slots = [(-10,25),(10,25),(-27,17),(27,17),(0,11),(-44,8),(44,8),(-17,8),(17,8),(-32,-4),(32,-4),(-6,-5),(8,-6),(-21,-16),(21,-16)]
    for (i,k) in round.pile.prefix(15).enumerated() {
        let t = 0.55-round.bounce
        let jiggle = round.bounce*sin(t*24+Double(i))*5
        let lift = i == round.pile.count-1 ? 28*pow(max(0,1-t*4),2):0
        motif(g,Double(slots[i].0)+round.sway+jiggle,Double(slots[i].1)-lift-abs(jiggle),9,k,Double(i)*0.43+jiggle*0.16)
    }
}

struct Sky: View {
    let round:Round
    let poster:Bool
    var body: some View {
        Canvas { g,size in
            for (i,point) in [(34,101),(78,40),(146,132),(211,29),(316,153),(261,92),(102,184),(335,249),(43,254),(281,216),(181,84),(118,282),(302,57)].enumerated() {
                let x = Double(point.0), y = Double(point.1)
                let r:Double = i%3 == 0 ? 5:2
                var p = Path()
                p.move(to:CGPoint(x:x-r,y:y))
                p.addLine(to:CGPoint(x:x+r,y:y))
                p.move(to:CGPoint(x:x,y:y-r*1.3))
                p.addLine(to:CGPoint(x:x,y:y+r*1.3))
                g.stroke(p,with:.color(paper.opacity(0.52)),lineWidth:1.5)
            }
            if poster {
                g.fill(Path(ellipseIn:CGRect(x:284,y:24,width:56,height:56)),with:.color(paper))
                g.fill(Path(ellipseIn:CGRect(x:299,y:15,width:51,height:51)),with:.color(ink))
            }
            let art = [Drop(kind:.gold,x:85,y:114,speed:180),Drop(kind:.star,x:195,y:76,speed:113),Drop(kind:.stone,x:289,y:174,speed:105),Drop(kind:.star,x:129,y:152,speed:150)]
            for d in poster ? art : round.drops {
                let r:Double = poster ? (d.kind == .gold ? 26:18):13
                var trail = Path()
                for offset in [-0.37,0.0,0.37] {
                    let x = d.x+offset*r
                    trail.move(to:CGPoint(x:x,y:d.y-r*1.35))
                    trail.addLine(to:CGPoint(x:x,y:d.y-r*1.35-d.speed*(offset == 0 ? 0.23:0.12)))
                }
                g.stroke(trail,with:.color((d.kind == .gold ? honey:paper).opacity(0.48)),lineWidth:1.6)
                motif(g,d.x,d.y,r,d.kind,d.y*0.006)
            }
            if poster { canopy(g,184,226,168) }
            else { canopy(g,round.center,round.lip,120,round) }
        }.frame(width:368,height:306).background(ink).clipShape(RoundedRectangle(cornerRadius:18))
    }
}
