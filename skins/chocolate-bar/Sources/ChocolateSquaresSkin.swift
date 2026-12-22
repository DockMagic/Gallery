import DockMagicKit
import SwiftUI

func cocoa(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

struct ChocolateSquaresSkin: DockSkin {
    let id = "chocolate-squares"
    let name = "Chocolate Squares"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: cocoa(0xffbb69).opacity(0.09),
                   text: cocoa(0xfff3d6), secondaryText: cocoa(0xffdfb6), separator: cocoa(0xcd9363))
    }
    func background(_ c: SkinContext) -> some View { ChocolateBar(c: c) }
}

func polygon(_ points: [CGPoint]) -> Path {
    var p = Path()
    p.addLines(points)
    p.closeSubpath()
    return p
}

func shade(_ g: inout GraphicsContext, _ path: Path, _ colors: [Int], _ a: CGPoint, _ b: CGPoint) {
    g.fill(path, with: .linearGradient(Gradient(colors: colors.map(cocoa)), startPoint: a, endPoint: b))
}

// Four sloping faces meet at mitred corners under a rounded satin crown.
func mould(_ g: inout GraphicsContext, _ r: CGRect, _ hot: Bool, small: Bool = false) {
    let d = min(small ? 2.7 : 6.5, min(r.width,r.height)*0.14)
    let face = r.insetBy(dx:d,dy:d)
    func corners(_ f: CGRect) -> [CGPoint] {
        [CGPoint(x:f.minX,y:f.minY), CGPoint(x:f.maxX,y:f.minY),
         CGPoint(x:f.maxX,y:f.maxY), CGPoint(x:f.minX,y:f.maxY)]
    }
    let a = corners(r), b = corners(face)
    let outline = Path(roundedRect:r,cornerRadius:d*0.9)
    var layer = g
    layer.clip(to:outline)
    shade(&layer,outline,[0x683525,0x35150f,0x190906],a[0],a[2])
    let ramps = hot ?
        [[0x8b4121,0xf9b66b,0xffe4a5],[0x361109,0x8a391a,0xe4924d],[0x250c06,0x61260e,0xad5628],[0x8a3917,0xffcb80,0xffe4a5]] :
        [[0x522419,0xa56143,0xd59168],[0x180805,0x46170c,0x81422a],[0x120403,0x371009,0x642d1a],[0x35130b,0x82412a,0xbc7450]]
    for i in 0..<4 {
        let j = (i+1)%4
        let start = CGPoint(x:(a[i].x+a[j].x)/2,y:(a[i].y+a[j].y)/2)
        let end = CGPoint(x:(b[i].x+b[j].x)/2,y:(b[i].y+b[j].y)/2)
        shade(&layer,polygon([a[i],a[j],b[j],b[i]]),ramps[i],start,end)
    }
    let crown = Path(roundedRect:face.insetBy(dx:-0.6,dy:-0.6),cornerRadius:d*0.78)
    layer.opacity = 0.91
    shade(&layer,crown,hot ? [0x85442b,0x622b19,0x45190e] : [0x603122,0x452017,0x30110c],b[0],CGPoint(x:face.minX+face.height*0.33,y:face.maxY))
    layer.stroke(crown,with:.linearGradient(Gradient(colors:[cocoa(hot ? 0xffdf98 : 0xf5b487),cocoa(0x773d29),cocoa(0x230a06)]),startPoint:b[0],endPoint:CGPoint(x:b[0].x+6,y:b[2].y)),lineWidth:hot ? 1.35 : 0.75)
    if hot { layer.stroke(outline,with:.color(cocoa(0xffba62)),lineWidth:2) }
}

func tilt(_ s: CGSize) -> Double {
    -min(4, 220.0 / Double(max(1,max(s.width,s.height))))
}

struct Square: View {
    let hot: Bool
    let down: Bool
    let size: CGSize
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack {
            Canvas { g,s in
                let r = CGRect(origin:.zero,size:s)
                mould(&g,r,false)
                if hot {
                    g.fill(Path(roundedRect:r,cornerRadius:4),with:.color(cocoa(0x190804)))
                }
            }
            Canvas { g,s in mould(&g,CGRect(origin:.zero,size:s),true) }
                .rotationEffect(.degrees(hot ? tilt(size) : 0))
                .offset(y:hot ? -1.7 : 0)
                .opacity(hot ? 1 : 0)
            Canvas { g,s in
                for (x,k) in [(s.width-9,7.2),(s.width-18,5.5)] {
                    let y = s.height-3.3
                    let p = polygon([CGPoint(x:x-k/2,y:y),CGPoint(x:x-1,y:y-k*0.65),CGPoint(x:x+k/2,y:y-k*0.32),CGPoint(x:x+k/3,y:y+k*0.35),CGPoint(x:x-k/3,y:y+k*0.39)])
                    shade(&g,p,[0xffc480,0xd88748,0x441608],CGPoint(x:x,y:y-k*0.6),CGPoint(x:x,y:y+k*0.35))
                    g.stroke(p,with:.color(cocoa(0x1d0803)),lineWidth:0.65)
                }
            }.offset(y:hot ? 3 : -4).opacity(hot ? 1 : 0)
        }
        .frame(width:size.width,height:size.height)
        .scaleEffect(down ? 0.96 : 1)
        .animation(reduce ? nil : .easeOut(duration:0.23),value:hot)
        .animation(reduce ? nil : .easeOut(duration:0.12),value:down)
    }
}

func nut(_ g: inout GraphicsContext, _ center: CGPoint, _ diameter: CGFloat) {
    let d = diameter/2
    let r = CGRect(x:center.x-d,y:center.y-d,width:diameter,height:diameter)
    g.fill(Path(ellipseIn:r.offsetBy(dx:0,dy:1)),with:.color(cocoa(0x1b0704)))
    g.fill(Path(ellipseIn:r),with:.radialGradient(Gradient(colors:[0xffdfa1,0xc87c3e,0x853d1e,0x41160b].map(cocoa)),center:CGPoint(x:center.x-d*0.4,y:center.y-d*0.54),startRadius:0,endRadius:d*1.45))
    var p = Path()
    p.move(to:CGPoint(x:center.x+d*0.28,y:center.y-d*0.85))
    p.addQuadCurve(to:CGPoint(x:center.x-d*0.15,y:center.y+d*0.7),control:CGPoint(x:center.x-d*0.6,y:center.y-d*0.2))
    g.stroke(p,with:.color(cocoa(0x713111).opacity(0.65)),lineWidth:d*0.18)
}

func sweep(_ t: Double) -> Double {
    t.truncatingRemainder(dividingBy:20)/16 * 1.5 - 0.25
}

struct ChocolateBar: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let w = s.width, h = s.height
                let bar = CGRect(origin:.zero,size:s)
                shade(&g,Path(bar),[0x552416,0x210b06,0x100403,0x361008],.zero,CGPoint(x:side ? w : 0,y:side ? 0 : h))
                if let add = c.addButton, let gear = c.settingsButton {
                    let controls = add.union(gear)
                    let room = side ? h-controls.maxY : w-controls.maxX
                    let span = side ? w : h
                    func pt(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
                        side ? CGPoint(x:u*w,y:h-v) : CGPoint(x:w-v,y:u*h)
                    }
                    let edge = [pt(0,room+(side ? 20 : 27)),pt(0.18,room+6),pt(0.34,room-2),pt(0.52,room*0.6),pt(0.69,room-1),pt(0.88,room+4),pt(1,room+(side ? 18 : 23))]
                    let foil = polygon(edge+[pt(1,0),pt(0,0)])
                    shade(&g,foil,[0x874210,0xffdc74,0xfff4b7,0xbc6b12,0xfac244,0x9a4d08,0xffed92,0xb56414],pt(0,0),pt(1,0))
                    for i in 0..<6 {
                        let a = edge[i], b = edge[i+1], f = pt((CGFloat(i)+0.75)/6,0)
                        shade(&g,polygon([a,b,f]),i%2==0 ? [0xfff9c6,0xe7a52d,0x854106] : [0x9c570d,0xffd55a,0xfff3a6],a,b)
                    }
                    var fold = Path()
                    fold.addLines(edge)
                    g.stroke(fold,with:.color(cocoa(0xffea93)),lineWidth:1)
                    if !side, let line = c.separator {
                        let x = (line.maxX+controls.minX)/2
                        let d = min(12,controls.minX-line.maxX-2,span*0.25)
                        if d >= 6 {
                            for i in -1...1 { nut(&g,CGPoint(x:x+(i==0 ? 1 : -1),y:h/2+CGFloat(i)*d*1.17),i==0 ? d : d*0.92) }
                        }
                    }
                }
                if side, let pin = c.pinButton, let first = c.tiles.first {
                    let d = min(12,first.minY-4,pin.minX-5,w-pin.maxX-5)
                    if d >= 6 {
                        for x in [pin.minX/2,(pin.maxX+w)/2] { nut(&g,CGPoint(x:x,y:first.minY/2),d) }
                    }
                }
                if let r = c.addButton { mould(&g,r,c.hoveredControl == .add,small:true) }
                if let r = c.settingsButton { mould(&g,r,c.hoveredControl == .settings,small:true) }
                if let r = c.pinButton { mould(&g,r,c.hoveredControl == .pin,small:true) }
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                Square(hot:c.hoveredIndex == i,down:c.pressedIndex == i,size:r.size)
                    .position(x:r.midX,y:r.midY)
            }
            DMAnimation(c,fps:8) { t in
                Canvas { g,s in
                    let length = side ? s.height : s.width
                    let x = sweep(t)*length
                    let band = min(130,length*0.16)
                    guard x > -band*1.5 && x < length+band*1.5 else { return }
                    let a = side ? CGPoint(x:0,y:x-band) : CGPoint(x:x-band,y:0)
                    let b = side ? CGPoint(x:band*0.55,y:x+band) : CGPoint(x:x+band,y:band*0.55)
                    g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[.clear,cocoa(0xffd299).opacity(0.095),.clear]),startPoint:a,endPoint:b))
                }
            }
        }
    }
}
