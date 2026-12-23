import DockMagicKit
import SwiftUI

struct CandlePass: View {
    let context: SkinContext
    let frame: GalleryFrame
    @State private var start: Double?
    @State private var finished = false

    var body: some View {
        if !finished {
            DMAnimation(context, fps: 20) { seconds in
                let progress = frame.candleProgress(at: seconds, since: start)
                Candle(frame: frame, progress: progress)
                    .onAppear {
                        if start == nil { start = seconds }
                    }
                    .onChange(of: progress >= 1) { _, complete in
                        // Remove the animation entirely while the pointer rests here.
                        if complete { finished = true }
                    }
            }
        }
    }
}

extension GalleryFrame {
    var track: CGRect {
        CGRect(x:(outer.minX+face.minX)/2, y:(outer.minY+face.minY)/2,
               width:(outer.width+face.width)/2, height:(outer.height+face.height)/2)
    }

    var duration: Double { min(4.6,2.1+(track.width+track.height)*0.0058) }

    func candleProgress(at seconds: Double, since start: Double?) -> Double {
        guard let start else { return 0 }
        return min(1, max(0, (seconds - start) / duration))
    }

    // One clockwise circuit starting at the lower left, measured by arc length.
    func wick(_ phase: Double) -> CGPoint {
        let r = track
        var distance = min(1,max(0,phase))*2*(r.width+r.height)
        if distance <= r.height { return CGPoint(x:r.minX,y:r.maxY-distance) }
        distance -= r.height
        if distance <= r.width { return CGPoint(x:r.minX+distance,y:r.minY) }
        distance -= r.width
        if distance <= r.height { return CGPoint(x:r.maxX,y:r.minY+distance) }
        return CGPoint(x:r.maxX-(distance-r.height),y:r.maxY)
    }
}

struct Candle: View {
    let frame: GalleryFrame
    let progress: Double

    var body: some View {
        // Only update the patch around the light, even on a five-wide frame.
        let p = frame.wick(progress)
        let reach = min(51,frame.corner*1.75)
        let radius = 1.6*reach
        Canvas { g,_ in
            guard progress > 0 && progress < 1 else { return }
            g.translateBy(x:radius-p.x,y:radius-p.y)
            let fade = min(1,min(progress,1-progress)*10)
            let field = Path(frame.outer.insetBy(dx:-7,dy:-7))
            var halo = field
            halo.addRect(frame.face)
            g.opacity = fade
            g.blendMode = .plusLighter
            g.clip(to:halo,style:FillStyle(eoFill:true))
            func glow(_ center: CGPoint, _ radius: CGFloat, _ color: Color) {
                g.fill(field,with:.radialGradient(Gradient(colors:[color,color.opacity(0)]),
                                                  center:center,startRadius:0,endRadius:radius))
            }
            glow(p,reach*0.6,Color(gilt:0xff780a).opacity(0.49))
            g.clip(to:frame.ring,style:FillStyle(eoFill:true))
            let lag = reach/(4*(frame.track.width+frame.track.height))
            glow(frame.wick(progress-lag),reach,Color(gilt:0xff910d).opacity(0.64))
            glow(p,reach*0.56,Color(gilt:0xffbe40).opacity(0.81))
            glow(p,reach*0.165,Color(gilt:0xfff4c3))
        }
        .frame(width:2*radius,height:2*radius)
        .position(p)
        .blendMode(.screen)
    }
}
