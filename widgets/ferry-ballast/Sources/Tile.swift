import SwiftUI
import DockMagicKit

extension Press {
    // Wide stern, painted waterline, wheelhouse, twin funnels and flag.
    func miniature(_ frame: Frame, _ simple: Bool, _ detailed: Bool) {
        let game = frame.game
        box(navy,-31,-19,62,15)
        for s in [-1.0,1.0] {
            box(red,s*23-5,-29,10,19)
            box(navy,s*23-6,-31,12,6)
        }
        if !simple {
            box(navy,-1.5,-40,3,17)
            poly(red,1,-40,15,-36,1,-32)
        }
        box(whiteInk,-17,-26,34,11)
        box(red,-20,-28,40,4)
        box(paper,-36,-16,72,21)
        for k in -1...1 { box(navy,Double(k)*10-3.5,-22,7,5) }
        box(petrol,-36,-13,72,14)
        if detailed {
            for i in -3...3 {
                let x = Double(i)*9.7
                box(surf,x-3,-6,6,0.7)
                box(surf,x-3,0,6,0.7)
            }
            for s in [-1.0,1.0] {
                box(whiteInk,s*23-5,-23,10,2.5)
                box(tan,s*35-1,-11,3,13)
                dot(whiteInk,s*35,-12,2.4)
                dot(s < 0 ? red : petrol,s*35,-12,1.5)
            }
        }
        if let game {
            var depths = Array(repeating:0,count:7)
            for item in game.loads.dropLast(frame.driving ? 1 : 0) {
                let d = depths[item.lane]
                let size = 0.19 + 0.015*Double(d)
                at(Double(item.lane-3)*9.7,-7+Double(d)*6,size).vehicle(item.vehicle,detailed:detailed)
                depths[item.lane] += 1
            }
        }
        poly(whiteInk,-48,4,48,4,39,20,-39,20)
        poly(navy,-49,7,49,7,40,22,-40,22)
        poly(red,-43,16,43,16,38,23,-38,23)
        if !simple {
            for x in [-34.0,34.0] {
                dot(whiteInk,x,11,4.5)
                dot(red,x,11,2.5)
            }
            box(paper,-15,9,30,3)
        } else {
            if game?.loads.isEmpty != false {
                box(whiteInk,-28,-13,56,7)
                for x in [-18.0,0.0,18.0] { box(navy,x-5,-13,10,7) }
            }
        }
    }
    func tileArt(_ frame: Frame,_ w: Double,_ h: Double) {
        let simple = h < 26
        box(sky,0,0,w,h)
        dot(sun,w*0.79,h*0.32,min(w*0.17,h*0.25))
        if !simple {
            poly(petrol,0,h*0.51,w*0.1,h*0.43,w*0.45,h*0.69,0,h*0.69)
            poly(petrol,w*0.64,h*0.68,w,h*0.46,w,h*0.69)
            at(w*0.16,h*0.22,min(w/165,h/95)).bird()
            if h >= 54 {
                at(w*0.265,h*0.11,min(w/275,h/145)).bird()
                poly(whiteInk,w*0.66,h*0.27,w*0.78,h*0.24,w*0.83,h*0.2,w*0.87,h*0.2,w*0.91,h*0.24,w,h*0.27)
                let tower = at(w*0.08,h*0.51,h/100)
                tower.poly(whiteInk,-4,0,-2,-15,2,-15,4,0)
                tower.box(red,-3,-10,6,4)
                tower.box(navy,-3,-17,6,3)
                tower.poly(red,-4,-17,0,-21,4,-17)
            }
        }
        box(sea,0,h*0.68,w,h*0.32)
        box(surf,w*0.08,h*0.85,w*0.66,max(1,h*0.04))
        box(whiteInk,w*0.6,h*0.9,w*0.28,max(1,h*0.03))
        let factor = min(w/109,h/(simple ? 69 : 80)) * (1-0.13*frame.listingProgress)
        let angle = abs(frame.degrees) * .pi / 180
        let stretch = simple ? min(1.33 - 0.015*abs(frame.degrees),w/(factor*108)) : 1
        let keel = factor * (23*cos(angle) + 40*stretch*sin(angle))
        let y = min(h * ((simple ? 0.54 : 0.57) + 0.065*frame.dip), h*0.98 - keel)
        var ship = at(w/2,y,factor,frame.degrees)
        if simple {
            ship.g.scaleBy(x:stretch,y:1)
        }
        ship.miniature(frame,simple,h >= 70)
        if let move = frame.move, let v = move.old.queue.first {
            if let lane = move.lane, frame.driving {
                let t = ease(frame.time/0.5)
                let x = mix(-35,Double(lane-3)*9.7,t)
                let dest = -7.0+6*Double(move.old.count(lane))
                ship.at(x,mix(0.65*h/factor,dest,t),mix(0.85,0.21,t)).vehicle(v,detailed:false)
            } else if move.lane == nil {
                let t = ease(frame.time/0.3)
                ship.at(mix(0,-w/factor*0.7,t),20,0.68).vehicle(v,detailed:false)
            }
        }
    }
}

struct FerryBallastTile: View {
    let c: TileContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    @ObservedObject private var model = Harbor.shared
    var body: some View {
        let scene = SceneData(model,c.isPreview,c.previewState,c.previewExample,reduced)
        let w = c.size.width, h = c.size.height
        let wide = w > 1.65*h
        let artWidth = wide ? w*0.53 : w
        let artHeight = wide ? h : h < 34 ? h-12 : h < 54 ? h-16 : h*0.56
        let shape = RoundedRectangle(cornerRadius:min(10,h*0.17),style:.continuous)
        let accent: Color = c.isPressed ? red : c.isPopupOpen ? navy : sun
        let line: Double = min(h/26,c.isPressed ? 3 : c.isHovered || c.isPopupOpen ? 2 : 0)
        ZStack {
            if scene.move != nil {
                DMAnimation(c,fps:30) { _ in art(Frame(scene)) }
                    .frame(width:artWidth,height:artHeight)
                    .position(x:artWidth/2,y:artHeight/2)
            } else {
                art(Frame(scene)).frame(width:artWidth,height:artHeight)
                    .position(x:artWidth/2,y:artHeight/2)
            }
            let tw = wide ? w-artWidth : w
            let th = wide ? h : h-artHeight
            caption(scene,tw,th,wide)
                .frame(width:tw,height:th)
                .background(c.isPressed ? sun : c.isHovered ? whiteInk : paper)
                .position(x:w-tw/2,y:h-th/2)
        }
        .frame(width:w,height:h)
        .clipShape(shape)
        .overlay { shape.strokeBorder(accent,lineWidth:line) }
        .tileValue(description(scene))
    }
    func art(_ frame: Frame) -> some View {
        Canvas { g,size in Press(g:g).tileArt(frame,size.width,size.height) }.clipped()
    }
    func status(_ scene: SceneData) -> String {
        switch scene.status {
        case .loading: "Loading"
        case .readError: "Retry"
        case .writeError: "Unsaved"
        case .ready: scene.game == nil ? "Play" : "Ready"
        }
    }
    func description(_ scene: SceneData) -> String {
        guard scene.status == .ready, scene.record > 0 else { return "Ferry Ballast, " + status(scene) }
        return "Ferry Ballast, best \(scene.record) tonnes, tilt \(signed(scene.game?.tilt ?? 0))"
    }
    @ViewBuilder func caption(_ scene: SceneData,_ w:Double,_ h:Double,_ wide:Bool) -> some View {
        let value = scene.record > 0 && scene.status == .ready
        let tiny = w < 40
        let word = scene.status == .loading && tiny ? "Wait" : scene.status == .writeError ? "Retry" : status(scene)
        let caption = value ? (tiny ? "\(scene.record)t" : tonnes(scene.record)) : word
        let tall = h >= 25
        let title = scene.game?.listed == true ? "LISTED" : scene.game?.ended == true ? "FULL" : "FERRY"
        let big = wide && w >= 104
        let valueSize = max(tall && h >= 29 ? 17.0 : 11.0,min(32,h*(tall ? 0.55 : 0.82)))
        let wordSize = max(10,min(18,w/4.2,h*0.8))
        VStack(spacing:0) {
            if tall {
                Text(big ? "FERRY BALLAST" : value ? (w > 68 ? "\(title) · BEST" : "BEST") : "FERRY")
                    .font(posterFont(max(10,min(h*0.23,w*(big ? 0.135 : 0.14))))).foregroundStyle(rust)
                    .lineLimit(1).minimumScaleFactor(0.85)
            }
            HStack(spacing:tiny ? 1 : big ? 5 : 2) {
                if value && (!tall || big) {
                    Text("Best").font(posterFont(big ? 20 : 10)).foregroundStyle(big ? navy : rust)
                }
                Text(caption).font(posterFont(value ? valueSize : wordSize))
                    .foregroundStyle(navy).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            }
        }.padding(.horizontal,tiny ? 1 : 3)
    }
}
