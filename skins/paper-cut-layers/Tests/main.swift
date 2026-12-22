import SwiftUI
import DockMagicKit
import AppKit

func context(_ edge: DockEdge, _ u: CGFloat, _ count: Int) -> SkinContext {
    let side = edge != .bottom
    let step = side ? u * 0.99 : (count == 1 ? u * 0.84 : u * 2.44)
    let length = step * CGFloat(count)
    let size = side ? CGSize(width:u,height:length+u*0.96) : CGSize(width:length+u*1.2,height:u)
    var tiles: [CGRect] = []
    for i in 0..<count {
        let a = CGFloat(i)*step
        if side { tiles.append(CGRect(x:3,y:u*0.33+a,width:u-6,height:step-4)) }
        else { tiles.append(CGRect(x:6+a,y:4,width:step-6,height:u-8)) }
    }
    var c = SkinContext(size:size,edge:edge,tiles:tiles,hoveredIndex: count > 1 ? 1 : nil)
    if side {
        c.pinButton = CGRect(x:u*0.4,y:3,width:u*0.2,height:u*0.2)
        c.addButton = CGRect(x:0.2*u,y:length+u*0.53,width:u*0.26,height:u*0.26)
        c.settingsButton = c.addButton?.offsetBy(dx:u*0.35,dy:0)
        c.separator = CGRect(x:10,y:length+u*0.40,width:u-20,height:1)
    } else {
        c.addButton = CGRect(x:length+u*0.5,y:4,width:u*0.36,height:u*0.36)
        c.settingsButton = c.addButton?.offsetBy(dx:0,dy:u*0.44)
        c.separator = CGRect(x:length+u*0.2,y:9,width:1,height:u-18)
    }
    return c
}

func lum(_ r: Double,_ g: Double,_ b: Double) -> Double {
    func channel(_ x: Double) -> Double { x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4) }
    return 0.2126*channel(r) + 0.7152*channel(g) + 0.0722*channel(b)
}

@MainActor func contrast(_ c: SkinContext) {
    let renderer = ImageRenderer(content: PaperCutValleySkin().background(c))
    guard let image = renderer.cgImage else { expect(false,"image"); return }
    let rep = NSBitmapImageRep(cgImage:image)
    var worst = 100.0
    var at = ""
    for r in c.tiles {
        let rect = r.insetBy(dx:4,dy:4)
        for y in Int(rect.minY)..<Int(rect.maxY) {
            for x in Int(rect.minX)..<Int(rect.maxX) {
                guard let color = rep.colorAt(x:x,y:y)?.usingColorSpace(.sRGB) else { continue }
                let l = lum(color.redComponent,color.greenComponent,color.blueComponent)
                let ratio = (l+0.05)/(lum(2/255,32/255,35/255)+0.05)
                if ratio < worst { worst = ratio; at = "\(x),\(y)" }
            }
        }
    }
    print(c.edge,c.size, "min secondary",worst,"at",at)
    expect(worst >= 4.5, "secondary text over all sampled pixels")
}

func check(_ c:SkinContext) {
    let m = Valley(c)
    let key = "\(c.edge) \(c.size)"
    expect(m.sunY(12) < m.sunY(8) && m.sunY(8) < m.sunY(18),key+" day arc")
    expect(abs(m.sunY(0)-m.sunY(24)) < 0.01,"midnight")
    let obstacles = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap{$0}
    var clear = true
    var count = 0
    for d in 1...5 {
        let shift = m.shift(d,focus:1)
        let travel = m.side ? shift.height : shift.width
        let prev = m.shift(d-1,focus:1)
        expect(travel > (m.side ? prev.height : prev.width) && travel < m.bleed, "parallax order")
    }
    for frame in m.firs {
        let extent = frame.insetBy(dx:-0.44,dy:-0.44)
        clear = clear && !(obstacles+c.tiles).contains(where: {extent.intersects($0)}) && CGRect(origin:.zero,size:c.size).contains(extent)
        expect(frame.height >= 10 && frame.width >= 4, "visible fir")
        count += 1
    }
    expect(count > 0,key+" evergreen")
    expect(clear,key+" tree bounds")
    for hour in 0...24 {
        let disc = CGRect(x:m.sunX-m.radius,y:m.sunY(Double(hour))-m.radius,width:2*m.radius,height:2*m.radius)
        let region = m.byPin ? CGRect(origin:.zero,size:c.size) : m.field
        let swept = disc.insetBy(dx:-m.shift(1,focus:1).width,dy:-m.shift(1,focus:1).height)
        expect(region.contains(disc) && !obstacles.contains(where: {swept.intersects($0)}),key+" sun bounds")
        expect(!m.firs.contains(where: {swept.intersects($0)}),key+" sun clear of firs")
    }
    expect(m.flight(0) == nil && m.flight(3.5) != nil && m.flight(21) == nil && m.flight(47.5) != nil,key+" bird timing")
    var inside = true
    var lastX:CGFloat = -1
    for step in 30...200 {
        if let f = m.flight(Double(step)/10) {
            let top = min(-0.16,-0.36+0.216*f.wing)
            let bottom = max(0.19, -0.23+0.216*f.wing)
            let frame = CGRect(x:f.x-0.52*f.size,y:f.y+top*f.size,width:1.03*f.size,height:(bottom-top)*f.size)
            inside = inside && f.x > lastX && m.field.contains(frame)
            lastX = f.x
        }
    }
    expect(inside,key+" bird bounds")
}
for edge:DockEdge in [.bottom,.left,.right] {
    for u:CGFloat in [36,48,70,90] {
        for count in [1,2,6,17] { check(context(edge,u,count)) }
    }
    MainActor.assumeIsolated {
        contrast(context(edge,48,6))
        contrast(context(edge,70,1))
        contrast(context(edge,36,2))
        contrast(context(edge,80,6))
    }
}
