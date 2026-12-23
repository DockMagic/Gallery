import SwiftUI

private func rgb(_ hex:Int) -> Color {
    Color(red:Double(hex >> 16)/255,green:Double(hex >> 8 & 255)/255,blue:Double(hex & 255)/255)
}

enum Metal {
    static func draw(_ context: GraphicsContext, at center:CGPoint, diameter d:Double, finish:Finish) {
        var g = context
        let r = d/2
        g.translateBy(x:center.x,y:center.y)
        func p(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x*r,y:y*r) }
        let ball = Path(ellipseIn:CGRect(x:-r,y:-r,width:d,height:d))
        g.clip(to:ball)
        let bronze = finish == .bronze
        let satin = finish == .satin
        let sky = bronze ? [0x37160c,0xffc584,0xc17039,0x4b2113,0x160807] : [0x1d2738,0xbcd4eb,0x8098b4,0x354760,0x080d17]
        let floor = bronze ? [0x251009,0x84330d,0xffab55,0xffdfa9,0x54200c] : [0x070b14,0x353339,0xb29f8b,0xffebce,0x414658]
        if satin {
            g.fill(ball,with:.linearGradient(Gradient(colors:[0xf4fbff,0xadbed1,0x718298,0x484d57,0xcabfb2].map(rgb)),startPoint:p(-0.4,-1),endPoint:p(0.35,1)))
        } else {
            g.fill(ball,with:.linearGradient(Gradient(colors:sky.map(rgb)),startPoint:p(0,-1),endPoint:p(0,0.09)))
            var ground = Path()
            ground.move(to:p(-1,-0.19))
            ground.addQuadCurve(to:p(1,-0.23),control:p(0,0.39))
            ground.addLine(to:p(1,1))
            ground.addLine(to:p(-1,1))
            ground.closeSubpath()
            g.fill(ground,with:.radialGradient(Gradient(colors:floor.map(rgb)),center:p(-0.12,-1.16),startRadius:1.27*r,endRadius:2.22*r))
        }
        g.fill(ball,with:.radialGradient(Gradient(colors:[.clear,.black.opacity(0.12),.black.opacity(0.67),rgb(0xeaf4ff)]),center:.zero,startRadius:0.43*r,endRadius:r*1.015))
        // Project a single window onto the curved upper hemisphere.
        func panePoint(_ u:Double,_ v:Double)->CGPoint {
            let k = 1/sqrt(1+u*u+v*v)
            return p((0.88*u-0.18*v)*k-0.13,(0.18*u+0.88*v)*k-0.055)
        }
        var panes = Path()
        for u in [-1.38,-0.52] {
            for v in [-1.52,-0.65] {
                panes.move(to:panePoint(u,v))
                for j in 1...6 { panes.addLine(to:panePoint(u+Double(j)*0.125,v)) }
                for j in 1...6 { panes.addLine(to:panePoint(u+0.75,v+Double(j)*0.127)) }
                for j in 1...6 { panes.addLine(to:panePoint(u+0.75-Double(j)*0.125,v+0.762)) }
                for j in 1...6 { panes.addLine(to:panePoint(u,v+0.762-Double(j)*0.127)) }
                panes.closeSubpath()
            }
        }
        var glow = g
        glow.addFilter(.blur(radius:max(0.32,r*(satin ? 0.23 : 0.047))))
        glow.fill(panes,with:.linearGradient(Gradient(colors:[.white,.white.opacity(satin ? 0.28 : 0.83)]),startPoint:p(0,-0.72),endPoint:p(0,0.15)))
        var rim = Path()
        rim.move(to:p(0.52,-0.67))
        rim.addQuadCurve(to:p(0.77,0.32),control:p(0.98,-0.3))
        glow.stroke(rim,with:.color(.white.opacity(0.76)),lineWidth:r*0.08)
    }
}

struct Studio: View {
    let rig:Rig
    let pose:Pose
    let finish:Finish
    var body: some View {
        Canvas { g,size in
            let w = size.width, h = size.height, d = rig.d, y = rig.top
            func point(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
            func rect(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ r:Double=0)->Path {
                Path(roundedRect:CGRect(x:x,y:y,width:a,height:b),cornerRadius:r)
            }
            func fill(_ path:Path,_ colors:[Int],_ a:CGPoint,_ b:CGPoint) {
                g.fill(path,with:.linearGradient(Gradient(colors:colors.map(rgb)),startPoint:a,endPoint:b))
            }
            let horizon = h-1.17*d
            let base = h-0.7*d
            let lip = h-0.34*d
            let room = rect(0,0,w,h)
            g.fill(room,with:.radialGradient(Gradient(colors:[0x506278,0x273445,0x11161f].map(rgb)),center:point(w*0.38,horizon),startRadius:0,endRadius:w*0.69))
            fill(rect(0,horizon,w,h-horizon),[0x675244,0x423732,0x19171b],point(0,horizon),point(0,h))
            let lacquer = [0x090d14,0x8091a5,0x242d3a,0x080b10,0x010204,0x05070b,0x323944]
            func frame(_ inset:Double,_ level:Double,_ t:Double,_ bottom:Double) {
                for x in [inset,w-inset] {
                    fill(rect(x-t/2,level-t/2,t,bottom-level+t/2,t*0.46),lacquer,point(x-t/2,0),point(x+t/2,0))
                }
                fill(rect(inset-t/2,level-t/2,w-2*inset+t,t,t/2),lacquer,point(0,level-t/2),point(0,level+t/2))
            }
            frame(0.74*d,y-0.285*d,0.19*d,base+0.07*d)
            fill(rect(0.09*d,base,w-0.18*d,0.63*d,0.14*d),[0x192231,0x454f60,0x111723,0x020407],point(0,base),point(0,lip))
            frame(0.29*d,y,0.31*d,lip-0.04*d)
            for i in 0..<5 {
                let u = rig.x(i)
                let angle = pose.moves(i) ? pose.angle : 0
                let x = u+sin(angle)*rig.wire, v = y+cos(angle)*rig.wire
                let lift = (rig.wire+y-v)/d
                var reflection = g
                reflection.clip(to:rect(0,base,w,lip-base))
                reflection.opacity = 0.54/(1+lift*4)
                reflection.translateBy(x:x,y:base+d*(0.25+lift*0.26))
                reflection.scaleBy(x:1,y:-0.47)
                reflection.addFilter(.blur(radius:d*0.046))
                Metal.draw(reflection,at:.zero,diameter:d,finish:finish)
                for s in [-1.0,1] {
                    let anchor = u+s*d*0.23
                    let level = s < 0 ? y-0.285*d : y
                    var line = Path()
                    if s < 0 {
                        let start = y+0.155*d
                        line.move(to:point(anchor,level))
                        line.addLine(to:point(anchor+(x-anchor)*(y-0.155*d-level)/(v-level),y-0.155*d))
                        line.move(to:point(anchor+(x-anchor)*(start-level)/(v-level),start))
                    } else {
                        line.move(to:point(anchor,level))
                    }
                    line.addLine(to:point(x,v))
                    g.stroke(line,with:.color(rgb(s < 0 ? 0x9caec4 : 0xe3ebf6)),lineWidth:max(0.48,d*0.019))
                    fill(rect(anchor-0.045*d,level-0.06*d,0.09*d,0.19*d,0.035*d),[0x596473,0xf6e4c5,0x4e4540],point(anchor-0.045*d,0),point(anchor+0.045*d,0))
                }
                Metal.draw(g,at:point(x,v),diameter:d,finish:finish)
            }
            fill(rect(0.09*d,lip,w-0.18*d,d*0.28,0.09*d),[0x475264,0x12151d,0x030407,0x010204],point(0,lip),point(0,h-0.06*d))
            fill(rect(0.17*d,lip,w-0.34*d,max(0.5,d*0.028)),[0x364254,0xf4faff,0x546278,0xb2b7bf,0x353941],point(0,0),point(w,0))
        }.frame(width:rig.size.width,height:rig.size.height)
    }
}
