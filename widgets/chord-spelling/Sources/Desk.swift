import SwiftUI

struct Felt: View {
    var body: some View {
        ZStack {
            RadialGradient(colors:[paint(0x59683b),paint(0x1a4934),paint(0x082e25),paint(0x041d19)],
                           center:.top, startRadius:0,endRadius:510)
            Canvas { ctx, size in
                var flecks = Path()
                var seed = UInt64(63)
                func random() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 48) / 65536
                }
                for _ in 0..<Int(size.width*size.height/17) {
                    let x = random()*size.width, y = random()*size.height
                    flecks.move(to: CGPoint(x:x,y:y))
                    flecks.addLine(to: CGPoint(x:x+random()*2-1,y:y+1.5))
                }
                ctx.stroke(flecks,with:.color(cream.opacity(0.09)),lineWidth:0.65)
            }.drawingGroup()
        }
    }
}

struct GlassShade: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x:size.width/200,y:size.height/64)
            func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y) }
            func gradient(_ colors:[Int],_ start:CGPoint,_ end:CGPoint)->GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors.map(paint)),startPoint:start,endPoint:end)
            }
            let metal = gradient([0x6e4616,0xd2a351,0xffe6a0,0x98611e,0x472707],point(0,20),point(0,39))
            for x: CGFloat in [1,181] {
                ctx.fill(Path(roundedRect:CGRect(x:x,y:22,width:18,height:15),cornerRadius:4),with:metal)
                ctx.fill(Path(ellipseIn:CGRect(x:x+5,y:19,width:8,height:21)),with:metal)
            }
            var dome = Path()
            dome.move(to:point(13,48))
            dome.addCurve(to:point(33,6),control1:point(11,22),control2:point(19,8))
            dome.addQuadCurve(to:point(167,6),control:point(100,0))
            dome.addCurve(to:point(187,48),control1:point(181,8),control2:point(189,22))
            dome.addQuadCurve(to:point(13,48),control:point(100,67))
            
            ctx.fill(dome,with:gradient([0x002719,0x005b3c,0x19a56d,0x008656,0x00311f],point(13,0),point(187,0)),style:FillStyle())
            ctx.drawLayer { layer in
                layer.clip(to:dome)
                layer.opacity = 0.77
                layer.fill(dome,with:gradient([0x03281e,0x1b9e77,0x42d799,0x00894e,0x005c3c,0x002c1d],point(0,2),point(0,52)))
                layer.fill(Path(roundedRect:CGRect(x:33,y:12,width:130,height:4),cornerRadius:2),with:.color(.white.opacity(0.43)))
                layer.fill(Path(roundedRect:CGRect(x:38,y:19,width:72,height:1.8),cornerRadius:1),with:.color(.white.opacity(0.24)))
            }
            ctx.stroke(dome,with:.color(paint(0x59d594)),lineWidth:1)
            let lip = Path(ellipseIn:CGRect(x:12,y:42,width:176,height:16))
            ctx.fill(lip,with:gradient([0x593213,0xfed887,0x855122],point(0,42),point(0,58)))
            ctx.fill(Path(ellipseIn:CGRect(x:17,y:45,width:166,height:11)),with:gradient([0xe2a34d,0xfffdd5,0xffe08c],point(0,45),point(0,56)))
            ctx.fill(Path(ellipseIn:CGRect(x:42,y:47,width:116,height:7)),with:.color(paint(0xfffee1)))
            if size.width > 80 {
                let chain = gradient([0x7c4913,0xffde83,0x85511d],point(190,0),point(196,0))
                for y in stride(from:36,through:54,by:3) {
                    ctx.fill(Path(ellipseIn:CGRect(x:191.5,y:CGFloat(y),width:3,height:3.2)),with:chain)
                }
                ctx.fill(Path(roundedRect:CGRect(x:189.5,y:56,width:7,height:7),cornerRadius:3),with:chain)
            }
        }
    }
}

struct ScoreStaff: View {
    let tones: [Tone]
    var body: some View {
        Canvas { ctx,size in
            let step: CGFloat = 5.6
            let bottom = size.height/2 + step*4
            func line(_ x:CGFloat,_ y:CGFloat,_ x2:CGFloat,_ y2:CGFloat,_ w:CGFloat = 1) {
                var p = Path()
                p.move(to:CGPoint(x:x,y:y)); p.addLine(to:CGPoint(x:x2,y:y2))
                ctx.stroke(p,with:.color(ink.opacity(0.88)),lineWidth:w)
            }
            for i in 0...4 {
                let y = bottom - step*CGFloat(i*2)
                line(0,y,size.width-2,y)
            }
            line(size.width-8,bottom,size.width-8,bottom-step*8)
            line(size.width-2,bottom,size.width-2,bottom-step*8,3)
            // The spiral centres on G4, the second line.
            let clef = Text("𝄞").font(.custom("AppleSymbols",size:108)).foregroundColor(ink)
            ctx.draw(clef, at:CGPoint(x:24,y:bottom-step*4 + 4))
            // Shift the upper note of a second so the two pitches stay distinct.
            let x = size.width*0.66
            let ys = tones.map { bottom - CGFloat($0.step-2)*step }
            if let low = ys.first, let high = ys.last {
                if low >= bottom+step*2 { line(x-14,bottom+step*2,x+14,bottom+step*2,1.6) }
                if high <= bottom-step*10 { line(x-14,bottom-step*10,x+14,bottom-step*10,1.6) }
            }
            var lanes = [CGFloat]()
            for (i,tone) in tones.enumerated() {
                let y = ys[i]
                var local = ctx
                let second = i > 0 && tone.step - tones[i-1].step == 1
                local.translateBy(x:x + (second ? 15:0),y:y)
                local.rotate(by:.degrees(-20))
                local.fill(Path(ellipseIn:CGRect(x:-8.2,y:-4.9,width:16.4,height:9.8)),with:.color(ink))
                if tone.alter != 0 {
                    let lane = lanes.firstIndex { abs($0-y) >= 32 } ?? lanes.count
                    if lane == lanes.count { lanes.append(y) } else { lanes[lane] = y }
                    let mark = Text(tone.alter == -2 ? "𝄫" : Tone.mark(tone.alter)).font(.system(size:23,weight:.semibold)).foregroundColor(ink)
                    ctx.draw(mark,at:CGPoint(x:x - 25 - CGFloat(lane)*21,y:y-(tone.alter < 0 ? 3:0)))
                }
            }
        }
    }
}

struct Inlay: ButtonStyle {
    var selected = false
    var gold = false
    func makeBody(configuration: Configuration) -> some View {
        let lit = selected || gold
        return configuration.label
            .font(.system(size:13,weight:.semibold))
            .foregroundStyle(lit ? ink : cream)
            .background {
                let shape = RoundedRectangle(cornerRadius:7)
                shape.fill(lit ? wash(gold ? [0xffe8a3,0xe0aa4d] : [0xfff7d9,0xe4c896]) : wash([0x23533e,0x103c30,0x0b2e25]))
                    .shadow(color:.black.opacity(0.56),radius:1,y:2)
                    .overlay(shape.strokeBorder(lit ? cream : brass.opacity(0.52),lineWidth:1))
                    .overlay(shape.fill(.black.opacity(configuration.isPressed ? 0.2:0)))
            }
    }
}
