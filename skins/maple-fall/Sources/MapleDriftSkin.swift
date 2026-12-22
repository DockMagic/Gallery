import DockMagicKit
import SwiftUI

struct MapleDriftSkin: DockSkin {
    let id = "maple-drift"
    let name = "Maple Drift"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: amber.opacity(0.16), pressed: amber.opacity(0.19),
                   selected: amber.opacity(0.12), text: rgb(0xfff4da),
                   secondaryText: rgb(0xffdfae), separator: amber.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Grove(c: c) }
}

func rgb(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}
private let amber = rgb(0xffbc58)
private let hues = [0xff3023,0xff8314,0xffd536,0xdb1917,0xff6021]
private let blade = Path { p in
    p.move(to: CGPoint(x: 0, y: -10))
    let half = [(2,-5),(4,-6),(3,0),(9,-5),(8,-2),(11,-2),(6,3),(8,5),(2,5),(0,6)]
    for (x,y) in half { p.addLine(to: CGPoint(x:x,y:y)) }
    for (x,y) in half.reversed() { p.addLine(to: CGPoint(x:-x,y:y)) }
    p.closeSubpath()
}

private func leaf(_ g: GraphicsContext, _ x: Double, _ y: Double, _ size: Double,
                  _ angle: Double, _ i: Int, _ fold: Double = 1) {
    var a = g
    a.translateBy(x:x,y:y)
    a.rotate(by:.radians(angle))
    a.scaleBy(x:size*fold/21,y:size/21)
    let hue = hues[i % hues.count]
    a.fill(blade, with:.linearGradient(Gradient(colors:[rgb(hue),rgb(i % 5 == 2 ? 0xff9b05 : (i % 5 == 1 ? 0xe44300 : 0xad0812))]),
        startPoint:CGPoint(x:-3,y:-5),endPoint:CGPoint(x:6,y:8)))
    let ribs = Path { p in
        p.move(to:CGPoint(x:1,y:10))
        p.addLine(to:CGPoint(x:0,y:3))
        p.addLine(to:CGPoint(x:0,y:-7))
        for dx in [-7,7] {
            p.move(to:CGPoint(x:0,y:4))
            p.addLine(to:CGPoint(x:dx,y:0))
        }
    }
    a.stroke(blade,with:.color(rgb(0x571109).opacity(0.6)),lineWidth:0.7)
    a.stroke(ribs,with:.color(rgb(0xffdb72).opacity(0.6)),lineWidth:1)
}

private func nut(_ g: GraphicsContext, _ x: Double, _ y: Double, _ tilt: Double, _ scale: Double = 0.77) {
    var a = g
    a.translateBy(x:x,y:y)
    a.rotate(by:.radians(tilt))
    a.scaleBy(x:scale,y:scale)
    a.fill(Path(ellipseIn:CGRect(x:-4,y:-4,width:8,height:10)),with:
        .linearGradient(Gradient(colors:[rgb(0xffdf94),rgb(0xbe631e),rgb(0x783010)]),
                        startPoint:CGPoint(x:-3,y:0),endPoint:CGPoint(x:4,y:2)))
    a.fill(Path(CGRect(x:-0.7,y:-8,width:1.5,height:4)),with:.color(amber))
    let cap = Path(roundedRect:CGRect(x:-5,y:-6,width:10,height:4.7),cornerRadius:2)
    a.fill(cap,with:.color(rgb(0x713414)))
    a.stroke(cap,with:.color(rgb(0xf4ac59)),lineWidth:0.7)
    for i in -1...1 {
        a.fill(Path(ellipseIn:CGRect(x:Double(i)*2.5-0.6,y:-4.3,width:1.2,height:1.2)),with:.color(amber))
    }
}

func lift(_ t: Double) -> Double {
    guard t > 0 && t < 1 else { return 0 }
    return sin(.pi * pow(t,0.71))
}

func fall(_ t: Double, side: Bool) -> (Int,Double) {
    let cycle = floor(t/11)
    return (Int(abs(cycle)) % 997, (t-cycle*11)/(side ? 7 : 4))
}

func marginClip(_ g: inout GraphicsContext, _ c: SkinContext) {
    var mask = Path()
    for box in c.occupied {
        let radius = min(11,min(box.width,box.height)*0.22)
        mask.addPath(Path(roundedRect:box,cornerRadius:radius))
    }
    if let line = c.separator { mask.addRect(line) }
    g.clip(to:mask,options:.inverse)
}

// Reserve the full turning radius so no part of a leaf can disappear behind a tile.
func cornerRoom(_ point: CGPoint, _ size: CGSize, _ boxes: [CGRect]) -> Double {
    var room = min(point.x, size.width-point.x, point.y, size.height-point.y)
    for box in boxes {
        let dx = max(0, box.minX-point.x, point.x-box.maxX)
        let dy = max(0, box.minY-point.y, point.y-box.maxY)
        room = min(room,hypot(dx,dy))
    }
    return max(0,room-0.3)
}

func nextBoundary(_ r: CGRect, _ tiles: [CGRect], _ separator: CGRect?, _ width: CGFloat) -> CGFloat {
    let next = tiles.first { $0.minX >= r.maxX && $0.minX > r.minX }?.minX ?? width
    if let line = separator, line.minX >= r.maxX { return min(next,line.minX) }
    return next
}

func mound(_ g: GraphicsContext, _ x: Double, _ h: Double, _ gap: Double, _ i: Int) {
    guard gap >= 3 else { return }
    let d = i%2 == 0 ? 1.0 : -1.0
    let size = min(21,gap+10+Double(i%3))
    if gap > 10 { leaf(g,x,h-19,17,-0.3,0,min(1,gap/17)) }
    leaf(g,x-d*12,h-2.6,8,0.14*d,1,1.7)
    leaf(g,x+d*10,h-3,9,-0.18*d,0,1.6)
    leaf(g,x,h-size*0.57,size,0.18*d,[0,2,1][i%3],min(1,(gap+4)/size))
    leaf(g,x-d*4,h-4,12,-0.56*d,[2,1,0][i%3],1.2)
}

private struct Grove: View {
    let c: SkinContext
    @State private var gust: CGRect?
    @State private var start = Date.distantPast
    var side: Bool { c.edge != .bottom }
    var obstacles: [CGRect] {
        c.occupied + (c.separator.map { [$0] } ?? [])
    }

    func sideCorners(_ g: GraphicsContext, _ s: CGSize) {
        let boxes = obstacles
        for sign in [1.0,-1.0] {
            let x = sign > 0 ? 12.0 : s.width-12
            let center = CGPoint(x:x,y:11)
            let scale = min(1.28,cornerRoom(center,s,boxes)/8.2)
            if scale > 0.6 { nut(g,x,11,sign*0.5,scale) }
        }
        for j in 0...1 {
            let d = j == 0 ? 1.0 : -1.0
            let edge = j == 0 ? 0.0 : s.width
            let h = s.height
            leaf(g,edge+d*6,h-20-Double(j),16,-d*0.3,j*2,0.8)
            leaf(g,edge+d*15,h-4,11,d*0.24,2-j,1.4)
            leaf(g,edge+d*6,h-12,14,-d*0.45,3-j)
            leaf(g,edge+d*7,h-7,16,d*0.52,j+1,0.94)
        }
    }

    func sideMotion(_ g: GraphicsContext, _ s: CGSize, _ t: Double, _ age: Double) {
        let (n,f) = fall(t,side:true)
        for j in 0...1 {
            let x = j == 0 ? 6.0 : s.width-6
            let floorY = s.height-12
            let k = lift((age-Double(j)*0.12)/1.05)
            if k > 0 { leaf(g,x,floorY-19*k,12,Double(j)+k*3,j+1) }
            if j == n%2 && f < 1 {
                var a = g
                a.opacity = min(1, f*8, (1-f)*8)
                leaf(a,x,floorY-(1-f)*20,12,4*f,n)
            }
        }
    }

    func bottomHeap(_ g: GraphicsContext, _ s: CGSize) {
        let h = s.height, w = s.width
        let tiles = c.tiles.sorted { $0.minX < $1.minX }
        for (i,r) in tiles.enumerated() {
            let next = nextBoundary(r,tiles,c.separator,w)
            mound(g,(r.maxX+next)/2,h,next-r.maxX,i)
        }
        if let line = c.separator, let button = c.settingsButton {
            mound(g,(line.maxX+button.minX)/2,h,button.minX-line.maxX,2)
        }
        for j in 0...1 {
            let d = j == 0 ? 1.0 : -1.0
            let edge = j == 0 ? 0.0 : w
            let gap = j == 0 ? tiles.first?.minX ?? 12 : w-(c.settingsButton?.maxX ?? w-12)
            let x = edge+d*min(10,gap/2)
            leaf(g,x,h-24,17,d*0.22,j+1,min(1,gap/17))
            leaf(g,x,h-13,19,-d*0.28,0,min(1,gap/18))
            leaf(g,edge+d*18,h-4,12,d*0.2,1,1.5)
            leaf(g,edge+d*9,h-6,16,d*0.44,2)
            if h > 43 && gap >= 8 { nut(g,x,h-37,d*0.36,min(1.1,gap/12)) }
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors:[rgb(0x482414),rgb(0x27120e),rgb(0x39170c)],startPoint:.top,endPoint:.bottom)
            EllipticalGradient(colors:[amber.opacity(0.13),.clear],center:UnitPoint(x:0.37,y:0),endRadiusFraction:0.68)
            Canvas { g,s in
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    let r = c.tiles[i]
                    let rim = Path(roundedRect:r.insetBy(dx:-0.5,dy:-0.5),cornerRadius:min(10,min(r.width,r.height)*0.2))
                    g.stroke(rim,with:.color(amber.opacity(0.88)),lineWidth:1.3)
                }
                marginClip(&g,c)
                if side { sideCorners(g,s) }
                else { bottomHeap(g,s) }
            }
            DMAnimation(c,fps:10) { t in
                Canvas { g,s in
                    marginClip(&g,c)
                    let age = Date().timeIntervalSince(start)
                    if side { sideMotion(g,s,t,age); return }
                    if let r = gust, age < 1.35 {
                        let tiles = c.tiles.sorted { $0.minX < $1.minX }
                        let right = nextBoundary(r,tiles,c.separator,s.width)
                        let left = tiles.last { $0.maxX <= r.minX }?.maxX ?? 0
                        for j in 0...1 {
                            let x: CGFloat = j == 0 ? (left+r.minX)/2 : (r.maxX+right)/2
                            let k = lift((age-Double(j)*0.12)/1.05)
                            if k > 0 {
                                leaf(g,x,s.height-5-19*k,13,k*3+Double(j),j+1)
                                leaf(g,x,s.height-3-10*k,12,-k*2,j)
                            }
                        }
                    }
                    let (n,f) = fall(t,side:side)
                    if f < 1 {
                        let x: CGFloat = n%2 == 0 ? (c.tiles.first?.minX ?? 12)/2 : s.width-min(10,(s.width-(c.settingsButton?.maxX ?? s.width-12))/2)
                        let sway = sin(10*f)*1.8
                        leaf(g,x+sway,(s.height+22)*f-11,12,7*f,n,0.22+0.78*abs(cos(11*f)))
                    }
                }
            }
        }
        .onChange(of:c.hoveredIndex) { _, index in
            if let i = index, c.tiles.indices.contains(i) {
                gust = c.tiles[i]
                start = Date()
            }
        }
    }
}
