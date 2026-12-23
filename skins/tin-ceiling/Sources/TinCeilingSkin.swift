import DockMagicKit
import SwiftUI

func tin(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct TinCeilingSkin: DockSkin {
    let id = "tin-ceiling"
    let name = "Tin Ceiling"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: tin(0x69512a).opacity(0.08),
                   text: tin(0x202e3a), secondaryText: tin(0x414c55), separator: tin(0x645f54))
    }
    func background(_ c: SkinContext) -> some View { Ceiling(c: c) }
}

// A repeating die. Sample its slopes for raking light and expose zinc at the crests.
enum Die {
    static func height(_ x: Double, _ y: Double) -> Double {
        let edge = max(abs(x), abs(y))
        let diamond = abs(x) + abs(y)
        func rib(_ d: Double) -> Double { max(0, 1-d*d) }
        return 0.23 * rib((edge-0.78)/0.21) + 0.34 * rib(diamond/0.72) - 0.12 * rib((edge-1)/0.09)
    }
    static let stamp: Image? = {
        let n = 48
        var pixels = [UInt8]()
        for j in 0..<n {
            for i in 0..<n {
                let x = (Double(i)+0.5)/24-1
                let y = (Double(j)+0.5)/24-1
                let h = height(x,y)
                let slope = height(x+0.05,y+0.08)-height(x-0.05,y-0.08)
                let wear = min(1,max(0,(h-0.22)*9))
                let light = 205 + slope*430 - wear*54 + min(0,h)*280
                for channel in [light+13-17*wear,light+4,light-18+27*wear] {
                    pixels.append(UInt8(clamping: Int(channel)))
                }
                pixels.append(255)
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let cg = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                               space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                               provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent) else { return nil }
        return Image(decorative: cg, scale: 1)
    }()
}

func relief(_ g: inout GraphicsContext, _ rect: CGRect, _ radius: CGFloat, _ colors: [Int]) {
    g.fill(Path(roundedRect: rect, cornerRadius: radius), with: .linearGradient(
        Gradient(colors: colors.map(tin)), startPoint: CGPoint(x:rect.midX,y:rect.minY),
        endPoint: CGPoint(x:rect.midX,y:rect.maxY)))
}

struct Ceiling: View {
    let c: SkinContext
    var body: some View {
        let side = c.edge != .bottom
        let scale = min(1.6,max(0.92,(side ? c.size.width : c.size.height)/48))
        ZStack(alignment: .topLeading) {
            Canvas { g,size in
                let box = CGRect(origin:.zero,size:size)
                relief(&g,box,7,[0xfffced,0x696962,0x474a48])
                let step = scale * 0.85
                for (i,color) in [0x888984,0xfffbe2,0xc3bba5,0x757671].enumerated() {
                    let d = CGFloat(i+1)*step
                    g.fill(Path(roundedRect:box.insetBy(dx:d,dy:d),cornerRadius:7-d),with:.color(tin(color)))
                }
                for edge in 0..<4 {
                    var rail = g
                    let length = edge % 2 == 0 ? size.width : size.height
                    rail.translateBy(x:edge == 1 || edge == 2 ? size.width : 0,
                                     y:edge >= 2 ? size.height : 0)
                    rail.rotate(by:.degrees(Double(edge)*90))
                    var x = 6.0
                    var seed = edge*147+37
                    while x < length-8 {
                        let w = min(length-x-5,(4+18*grain(seed))*scale)
                        scuff(&rail,CGPoint(x:x+w/2,y:step*2.5),w,step*2.6,seed)
                        x += w + 5 + 27*grain(seed+1)
                        seed += 2
                    }
                }
                let d = 4.6*step
                g.clip(to:Path(roundedRect:box.insetBy(dx:d,dy:d),cornerRadius:3))
                let pitch = 9.5*scale
                if let stamp = Die.stamp {
                    g.fill(Path(box),with:.tiledImage(stamp,origin:CGPoint(x:d,y:d),scale:pitch/48))
                    for case let r? in [c.pinButton,c.addButton,c.settingsButton] {
                        let center = CGPoint(x:r.midX,y:r.midY)
                        g.fill(Path(box),with:.radialGradient(Gradient(colors:[tin(0xf6ecd5).opacity(0.99),tin(0xfaf2dc).opacity(0)]),
                            center:center,startRadius:8*scale,endRadius:19*scale))
                    }
                }
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = Rim.plate(c.tiles[i],side:side)
                Panel(c:c,index:i,rim:Rim(slot:c.tiles[i],side:side,scale:scale))
                    .frame(width:r.width,height:r.height).offset(x:r.minX,y:r.minY)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
}

struct Panel: View {
    let c: SkinContext
    let index: Int
    let rim: Rim
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let hot = c.hoveredIndex == index
        let down = c.pressedIndex == index
        let beads = rim.beads
        let d = rim.diameter
        ZStack {
            Canvas { g,_ in
                g.translateBy(x:3,y:3)
                let size = rim.size
                let box = CGRect(origin:.zero,size:size)
                let lifted = hot && !down
                relief(&g,box,d,[0xfffae4,0xb4ab98,0x756e60])
                // Rolled ribs share the same highlight across the valleys between domes.
                let x = rim.railX, y = rim.railY
                let paint = Gradient(colors:[0xfffceb,0xefe3c6,0xc9bea6,0x8b8476].map(tin))
                for origin in [0,size.width-x] {
                    let rail = CGRect(x:origin,y:y/2,width:x,height:size.height-y)
                    g.fill(Path(rail),with:.linearGradient(paint,startPoint:rail.origin,endPoint:CGPoint(x:rail.maxX,y:rail.minY)))
                }
                for origin in [0,size.height-y] {
                    let rail = CGRect(x:x/2,y:origin,width:size.width-x,height:y)
                    g.fill(Path(rail),with:.linearGradient(paint,startPoint:rail.origin,endPoint:CGPoint(x:rail.minX,y:rail.maxY)))
                }
                let well = box.insetBy(dx:x,dy:y)
                let face = Path(roundedRect:well,cornerRadius:d*0.5)
                g.fill(face,with:.color(tin(down ? 0xe1d6be : hot ? 0xfffef4 : 0xf6ecd4)))
                if lifted {
                    var inner = g
                    inner.clip(to:face)
                    let depth = min(2.4,y/2)
                    inner.fill(face,with:.linearGradient(Gradient(colors:[tin(0x756447).opacity(0.75),.clear]),
                        startPoint:well.origin,endPoint:CGPoint(x:well.minX,y:well.minY+depth)))
                    inner.fill(face,with:.linearGradient(Gradient(colors:[.white,.clear]),
                        startPoint:CGPoint(x:well.midX,y:well.maxY),endPoint:CGPoint(x:well.midX,y:well.maxY-depth)))
                }
                for (i,bead) in beads.enumerated() {
                    let rect = bead.rect()
                    emboss(&g,Path(ellipseIn:rect),rect,[0xfffdf2,0xfbf1d9,0xeee3ca,0xb9ad94])
                    let seed = 179*index+i
                    let wear = grain(seed/4+51)*0.58 + grain(seed+391)*0.42
                    if wear > 0.59 {
                        scuff(&g,bead.point,rect.width*(wear-0.24),rect.height*(wear-0.35),seed)
                    }
                }
                for p in rim.corners { rosette(&g,p,rim.rose) }
            }.padding(-3)
            if hot && !down && !reduced && !beads.isEmpty {
                DMAnimation(c,fps:12) { t in
                    Canvas { g,_ in
                        let n = beads.count
                        let head = Int(abs(t)*12) % n
                        for (k,i) in Rim.glints(head,count:n).enumerated() {
                            let rect = beads[i].rect()
                            g.fill(Path(ellipseIn:rect),with:.color(tin(0x44505a)))
                            let shine = beads[i].rect(k == 0 || k == 7 ? 0.72 : 0.91)
                            g.fill(Path(ellipseIn:shine.offsetBy(dx:-0.12,dy:-0.42)),with:.color(.white))
                        }
                    }
                }
            }
        }
        .compositingGroup()
        .shadow(color:.black.opacity(down ? 0.16 : hot ? 0.88 : 0.38),radius:hot ? 1.5 : 0.6,y:down ? 0 : hot ? 3.2 : 0.8)
        .scaleEffect(x:hot && !down && !reduced && rim.side ? 1.035 : 1,
                     y:hot && !down && !reduced && !rim.side ? 1.045 : 1)
        .offset(y:reduced ? 0 : down ? 0.65 : hot ? (rim.side ? -1.5 : -1.1) : 0)
        .animation(reduced ? nil : .spring(response:0.23,dampingFraction:0.53),value:down ? 2 : hot ? 1 : 0)
    }
}
