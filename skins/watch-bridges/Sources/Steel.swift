import SwiftUI

func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
}

func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r))
}
func grad(_ colors: [Int]) -> Gradient { Gradient(colors: colors.map(ink)) }
func linear(_ colors: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(grad(colors), startPoint: a, endPoint: b)
}
func turned(_ colors: [Int], _ x: CGFloat, _ y: CGFloat, _ rotation: Double = 0) -> GraphicsContext.Shading {
    .conicGradient(grad(colors), center: pt(x,y), angle: .radians(rotation))
}

let nickel = [0x54606b,0xffffff,0x9ca2a6,0x4b5059,0xecf4fc,0x88939f,0x313642,0xdfe3e3,0x54606b]
let gilt = [0x8d470a,0xffdc75,0xfffbc0,0xd08729,0x793605,0xf4b847,0xfff5ac,0xffd36a,0x8d470a]

func mainPlate(_ g: inout GraphicsContext, _ s: CGSize, side: Bool) {
    let outer = CGRect(origin: .zero, size: s)
    func border(_ d: CGFloat) -> Path {
        Path(roundedRect: outer.insetBy(dx:d, dy:d), cornerRadius: max(1,12-d))
    }
    g.fill(border(0), with: .color(ink(0x242328)))
    g.fill(border(0.65), with: linear(nickel, .zero, pt(side ? s.width : 173, side ? 230 : s.height)))
    g.stroke(border(2.4), with: .color(ink(0x292e35)), lineWidth: 1.3)
    g.clip(to: border(2.9))
    g.fill(Path(outer), with: .color(ink(0x85909e)))

    // Each abrasive pass overlaps and erases part of the previous swirls.
    let unit = min(1.32, max(0.72, min(s.width, s.height)/77))
    let r = (side ? 11.8 : 10.2) * unit
    let sheen = grad([0x5c6673,0xaebccc,0xf6f5ef,0xa9b1bb,0x6b7480,0x444d58,
                      0x8795a2,0xf2f4f2,0xabb3c0,0x707983,0x5c6673])
    var y = -r
    var row = 0
    while y < s.height + r {
        var x = -r + CGFloat(row % 2)*r*0.55
        var col = 0
        while x < s.width + r {
            let a = CGFloat(row)*3.87 + CGFloat(col)*2.241
            let b = CGFloat(col)*0.53 - CGFloat(row)*1.65
            let radius = r * (1 + 0.072*sin(a) + 0.045*cos(b))
            let cy = y + r * (0.09*sin(b) + 0.048*cos(a))
            let circle = disc(x,cy,radius)
            g.fill(circle, with: .conicGradient(sheen, center: pt(x,cy), angle: .radians(0.45*sin(a)+0.54*cos(b))))
            g.stroke(circle, with: .color(ink(0x29333e).opacity(0.32)), lineWidth: 0.62)
            for d: CGFloat in [0.61,0.83,0.94] {
                g.stroke(disc(x,cy,d*radius), with: .color(.white.opacity(0.18)), lineWidth: 0.56)
            }
            x += r * (1.02 + 0.10*sin(a))
            col += 1
        }
        y += r * (0.89 + 0.08*cos(CGFloat(row)*2.1))
        row += 1
    }
    g.fill(Path(outer), with: .linearGradient(Gradient(colors: [.black.opacity(0.14),.clear,.white.opacity(0.18),.clear,.black.opacity(0.19)]),
        startPoint: .zero, endPoint: side ? pt(s.width,0) : pt(0,s.height)))
    g.stroke(border(3), with: .color(.black.opacity(0.48)), lineWidth: 1.6)
}

func seat(_ g: inout GraphicsContext, _ f: CGRect, _ hover: Bool, _ pressed: Bool) {
    let x = f.midX, y = f.midY
    let r = min(f.width,f.height)*0.48
    let depth: CGFloat = pressed ? 1.3 : (hover ? -1.15 : 0)
    g.fill(disc(x,y,r+1.25), with: .color(ink(0x373237)))
    g.fill(disc(x,y+depth*0.4,r+0.6), with: turned(hover || pressed ? gilt : nickel,x,y))
    g.fill(disc(x,y+depth,r-1.15), with: linear(pressed ? [0xb0a899,0xf1ede1] : [0xfffef3,0xc6c5be],pt(x,y-r),pt(x,y+r)))
    g.stroke(disc(x,y+depth,r-1.15), with: .color(ink(0x665738)), lineWidth: 0.7)
}
