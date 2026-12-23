import DockMagicKit
import SwiftUI

struct RococoStuccoSkin: DockSkin {
    let id = "rococo-stucco"
    let name = "Rococo Stucco"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x162f4a), secondaryText: ink(0x314861), separator: ink(0x567899))
    }
    func background(_ c: SkinContext) -> some View { Salon(c:c) }
}

private func ink(_ n:Int) -> Color {
    Color(red:Double(n >> 16)/255, green:Double((n >> 8)&255)/255, blue:Double(n&255)/255)
}

struct Cartouche {
    let w,h,k,lean: CGFloat
    init(_ size:CGSize, _ index:Int) {
        w = size.width
        h = size.height
        k = min(w/52,h/54,1.7)
        lean = sin(CGFloat(index)*2.37+0.5)
    }
    var crown:CGFloat { w/2 + lean * min(w*0.054,9*k) }
    func transform(_ right:Bool,_ lower:Bool) -> CGAffineTransform {
        .init(a:right ? -k:k,b:0,c:0,d:lower ? -k:k,tx:right ? w:0,ty:lower ? h:0)
    }
    // Work in local units from each corner. Only the connecting ogee lengthens.
    var face:Path {
        var path = Path()
        for i in 0..<4 {
            let right = i==1 || i==2
            let t = transform(right,i>=2)
            let length = (right ? w-crown:crown)/k
            func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y).applying(t) }
            if i%2==0 {
                if i==0 { path.move(to:pt(0,16)) } else { path.addLine(to:pt(0,16)) }
                path.addCurve(to:pt(7,6),control1:pt(0,10),control2:pt(5,12))
                path.addCurve(to:pt(17,4),control1:pt(9,-1),control2:pt(13,2))
                path.addCurve(to:pt(length,2),control1:pt(21,6),control2:pt(length-6,2))
            } else {
                path.addCurve(to:pt(17,4),control1:pt(length-6,2),control2:pt(21,6))
                path.addCurve(to:pt(7,6),control1:pt(13,2),control2:pt(9,-1))
                path.addCurve(to:pt(0,16),control1:pt(5,12),control2:pt(0,10))
            }
        }
        path.closeSubpath()
        return path
    }
    func relief(_ g:inout GraphicsContext, gold:Bool) {
        let dark = ink(gold ? 0x87420d:0x596f86)
        let mid = ink(gold ? 0xe99a1b:0xd5dce2)
        let light = ink(gold ? 0xffed91:0xffffff)
        func carve(_ p:Path,_ d:CGFloat) {
            func stroke(_ y:CGFloat,_ width:CGFloat,_ color:Color) {
                g.stroke(p.offsetBy(dx:0,dy:y*k),with:.color(color),style:.init(lineWidth:width*k,lineCap:.round,lineJoin:.round))
            }
            stroke(0.65,d+0.75,dark)
            stroke(0,d,mid)
            stroke(-d*0.21,d*0.52,light)
        }
        carve(face,1.65)
        for lower in [false,true] {
            for right in [false,true] {
                let t = transform(right,lower)
                let curl = Path { p in
                    p.move(to:.init(x:10.5,y:5.2))
                    p.addCurve(to:.init(x:14,y:3.2),control1:.init(x:11,y:9.5),control2:.init(x:17.5,y:6.5))
                    p.addCurve(to:.init(x:5.5,y:7),control1:.init(x:11,y:-0.9),control2:.init(x:6,y:1))
                    p.addCurve(to:.init(x:0.3,y:16),control1:.init(x:5,y:15),control2:.init(x:-4,y:6))
                }

                let reach = (right ? w-crown:crown)/k
                let sweep = min(36,reach*0.41)
                let wave = Path { p in
                    p.move(to:.init(x:12,y:2))
                    p.addCurve(to:.init(x:reach,y:3),control1:.init(x:13+sweep,y:-1),control2:.init(x:reach-sweep,y:8))
                }
                carve(wave.applying(t),2.9)
                carve(curl.applying(t),3.35)
            }
            var fan = transform(false,lower)
            fan.tx = crown
            let scale:CGFloat = lower ? 0.84-lean*0.07:1.0+lean*0.06
            fan = fan.scaledBy(x:scale,y:scale).rotated(by:lean*0.1)
            for j in [2,-2,1,-1,0] {
                let x = CGFloat(j)
                let rib = Path { p in
                    p.move(to:.init(x:x*0.62,y:3.75))
                    p.addQuadCurve(to:.init(x:x*4.32,y:-4.0+x*x*0.89),control:.init(x:x*1.7,y:-0.4))
                }
                carve(rib.applying(fan),4.0-abs(x)*0.4)
            }
        }
    }
}

private struct Salon:View {
    let c:SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side:Bool { c.edge != .bottom }
    func wall(_ size:CGSize) -> Path {
        let length = side ? size.height:size.width
        let span = side ? size.width:size.height
        let r = min(16,span*0.22,length*0.23)
        var p = Path()
        p.move(to:.init(x:r,y:1))
        for far in [false,true] {
            let y:CGFloat = far ? span-1:1
            let sign:CGFloat = far ? -1:1
            var last = r
            let frames = far ? Array(c.tiles.reversed()):c.tiles
            func pt(_ x:CGFloat,_ d:CGFloat)->CGPoint { .init(x:far ? length-x:x,y:y+sign*d) }
            for f in frames {
                let m = side ? f.midY:f.midX
                let x = far ? length-m:m
                if x <= last || x >= length-r { continue }
                let a = (x-last)*0.34
                p.addCurve(to:pt(x,0),control1:pt(last+a,3.8),control2:pt(x-a,3.8))
                last = x
            }
            p.addLine(to:pt(length-r,0))
            p.addQuadCurve(to:pt(length-1,r),control:pt(length-1,0))
            p.addLine(to:pt(length-1,span-r-2))
            p.addQuadCurve(to:pt(length-r,span-2),control:pt(length-1,span-2))
        }
        p.closeSubpath()
        return side ? p.applying(.init(a:0,b:1,c:1,d:0,tx:0,ty:0)):p
    }
    var body:some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let path = wall(s)
                g.fill(path,with:.linearGradient(.init(colors:[ink(0xbcdcf3),ink(0x93bfdf),ink(0x80abce)]),startPoint:.zero,endPoint:CGPoint(x:side ? s.width:0,y:side ? 0:s.height)))
                g.clip(to:path)
                g.stroke(path,with:.color(ink(0x6589a9)),lineWidth:6)
                g.stroke(path,with:.color(.white),lineWidth:4)
                g.stroke(path,with:.color(ink(0xc6d8e7)),lineWidth:1.6)
                for (button,kind) in [(c.pinButton, SkinControl.pin),(c.addButton,.add),(c.settingsButton,.settings)] {
                    if let f = button, kind == c.hoveredControl || kind == c.pressedControl {
                        g.fill(Path(roundedRect:f,cornerRadius:5),with:.color(.white.opacity(c.pressedControl == kind ? 0.8:0.4)))
                    }
                }
            }
            let shadows = c.tiles.enumerated().map { i,r in
                let f = plate(r)
                return Cartouche(f.size,i).face.offsetBy(dx:f.minX+0.6,dy:f.minY+2.45)
            }
            DMAnimation(c,fps:6) { time in
                Canvas { g,s in
                    g.opacity = 0.36+0.16*sin(time*0.85)
                    for path in shadows {
                        g.stroke(path,with:.color(ink(0x173b61)),lineWidth:3)
                    }
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let f = plate(c.tiles[i])
                let down = c.pressedIndex == i
                let hot = (c.isPreview || c.dockVisible) && (c.hoveredIndex == i || down)
                let art = Cartouche(f.size,i)
                let animate = c.dockVisible && !reduced && !c.isPreview
                ZStack {
                    Canvas { g,_ in
                        g.translateBy(x:9,y:9)
                        g.fill(art.face,with:.color(ink(down ? 0xe2eaf1:0xfffdf8)))
                        art.relief(&g,gold:false)
                    }
                    .frame(width:f.width+18,height:f.height+18)
                    Canvas { g,_ in
                        g.translateBy(x:9,y:9)
                        art.relief(&g,gold:true)
                    }
                        .frame(width:f.width+18,height:f.height+18)
                        .mask {
                            LeafMask(progress:hot ? (c.isPreview ? 0.57:1):0)
                                .animation(animate ? (hot ? .easeInOut(duration:0.94):.linear(duration:0.01).delay(0.42)):nil,value:hot)
                        }
                        .opacity(hot ? 1:0)
                        .animation(animate && !hot ? .easeOut(duration:0.41):nil,value:hot)
                        .frame(width:f.width,height:f.height)
                }
                .frame(width:f.width,height:f.height)
                .offset(y:down && !reduced ? 1:0)
                .position(x:f.midX,y:f.midY)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
    func plate(_ r:CGRect)->CGRect {
        r.insetBy(dx:side ? r.width*0.093:(r.width > r.height*1.5 ? -1.3:1.5),dy:side ? min(7,r.height*0.086):3.8)
    }
}

struct LeafMask: View, Animatable {
    var progress:CGFloat
    var animatableData:CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var front:CGFloat { progress*1.10 - 0.05 }
    var body:some View {
        LinearGradient(stops:[
            .init(color:.white,location:max(0,front-0.05)),
            .init(color:.clear,location:min(1,front+0.05))
        ],startPoint:.topLeading,endPoint:.bottomTrailing)
    }
}
